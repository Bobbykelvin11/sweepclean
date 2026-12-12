import Foundation
import Photos
import UIKit

struct PhotoItem: Identifiable, Hashable {
    let asset: PHAsset
    let size: Int64
    var sharpness: Double? = nil
    var isScreenRecording: Bool = false
    var id: String { asset.localIdentifier }
    var duration: TimeInterval { asset.duration }

    var label: String {
        if asset.mediaType == .video { return formatDuration(duration) + " · " + ByteFormat.string(size) }
        return ByteFormat.string(size)
    }

    static func == (a: PhotoItem, b: PhotoItem) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

struct PhotoCluster: Identifiable {
    let items: [PhotoItem] // best first
    let isExact: Bool
    var id: String { items.first?.id ?? UUID().uuidString }
    var keeper: PhotoItem { items[0] }
    var extras: [PhotoItem] { Array(items.dropFirst()) }
}

/// PhotoKit scanner: huge videos, duplicate & similar photos (dHash), screenshots & screen
/// recordings, and blurry photos (Laplacian variance). Deletes go through PhotoKit, so iOS asks
/// for confirmation and keeps them in Recently Deleted for 30 days.
@MainActor
final class PhotoCleaner: ObservableObject {
    enum Section: String, CaseIterable, Identifiable {
        case similar = "Similar"
        case videos = "Videos"
        case screenshots = "Screenshots"
        case blurry = "Blurry"
        var id: String { rawValue }
        var title: String {
            switch self {
            case .similar: return "Duplicate & Similar Photos"
            case .videos: return "Huge Videos"
            case .screenshots: return "Screenshots & Screen Recordings"
            case .blurry: return "Blurry Photos"
            }
        }
    }

    @Published var authorization: PHAuthorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    @Published var scanning = false
    @Published var progress: Double = 0
    @Published var status = ""
    @Published var scanned = false
    @Published var videos: [PhotoItem] = []
    @Published var clusters: [PhotoCluster] = []
    @Published var screenshots: [PhotoItem] = []
    @Published var blurryCandidates: [PhotoItem] = []
    @Published var blurThreshold: Double = Sharpness.defaultBlurThreshold
    @Published var lastFreed: Int64?
    @Published var errorMessage: String?

    private var scanTask: Task<Void, Never>?
    private var control = ScanControl()

    var blurry: [PhotoItem] {
        blurryCandidates.filter { ($0.sharpness ?? .infinity) < blurThreshold }.sorted { ($0.sharpness ?? 0) < ($1.sharpness ?? 0) }
    }
    var hugeVideos: [PhotoItem] { videos.filter { $0.size >= 20_000_000 } }

    var reclaimable: Int64 {
        var seen = Set<String>()
        var total: Int64 = 0
        for item in clusters.flatMap(\.extras) + screenshots + blurry + hugeVideos where seen.insert(item.id).inserted {
            total += item.size
        }
        return total
    }

    func bytes(for section: Section) -> Int64 {
        switch section {
        case .similar: return clusters.flatMap(\.extras).reduce(0) { $0 + $1.size }
        case .videos: return hugeVideos.reduce(0) { $0 + $1.size }
        case .screenshots: return screenshots.reduce(0) { $0 + $1.size }
        case .blurry: return blurry.reduce(0) { $0 + $1.size }
        }
    }

    var hasAccess: Bool { authorization == .authorized || authorization == .limited }

    func requestAccessAndScan() async {
        if authorization == .notDetermined {
            authorization = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        }
        if hasAccess { scan() }
    }

    func cancel() {
        control.cancelled = true
        status = "Stopping…"
    }

    func scan() {
        guard hasAccess, !scanning else { return }
        scanning = true
        progress = 0
        status = "Reading your library…"
        lastFreed = nil
        let control = ScanControl()
        self.control = control
        scanTask = Task { [weak self] in
            let result = await Task.detached(priority: .userInitiated) { () -> ScanOutput in
                PhotoCleaner.runScan(control: control) { p, s in
                    Task { @MainActor in
                        self?.progress = p
                        self?.status = s
                    }
                }
            }.value
            guard let self else { return }
            self.videos = result.videos
            self.screenshots = result.screenshots
            self.blurryCandidates = result.blurryCandidates
            self.clusters = result.clusters
            self.scanning = false
            self.scanned = true
            self.status = ""
            self.progress = 1
        }
    }

    struct ScanOutput {
        var videos: [PhotoItem] = []
        var screenshots: [PhotoItem] = []
        var blurryCandidates: [PhotoItem] = []
        var clusters: [PhotoCluster] = []
    }

    // MARK: - Scanning (background)

    nonisolated static func fileSize(of asset: PHAsset) -> (Int64, String?) {
        let resources = PHAssetResource.assetResources(for: asset)
        let primaryTypes: [PHAssetResourceType] = asset.mediaType == .video ? [.video, .fullSizeVideo] : [.photo, .fullSizePhoto]
        let primary = resources.first { primaryTypes.contains($0.type) } ?? resources.first
        var total: Int64 = 0
        for r in resources {
            if let n = r.value(forKey: "fileSize") as? Int64 { total += n }
            else if let n = r.value(forKey: "fileSize") as? Int { total += Int64(n) }
        }
        return (total, primary?.originalFilename)
    }

    nonisolated static func runScan(control: ScanControl, progress: @escaping (Double, String) -> Void) -> ScanOutput {
        var out = ScanOutput()
        let byDate = PHFetchOptions()
        byDate.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]

        // Videos & screen recordings
        let videoFetch = PHAsset.fetchAssets(with: .video, options: byDate)
        var videos: [PhotoItem] = []
        var recordings: [PhotoItem] = []
        videoFetch.enumerateObjects { asset, i, stop in
            if control.cancelled { stop.pointee = true; return }
            let (size, name) = fileSize(of: asset)
            let isRecording = (name ?? "").hasPrefix("RPReplay")
            let item = PhotoItem(asset: asset, size: size, isScreenRecording: isRecording)
            videos.append(item)
            if isRecording { recordings.append(item) }
            if i % 50 == 0 { progress(0.1 * Double(i) / Double(max(videoFetch.count, 1)), "Measuring videos \(i)/\(videoFetch.count)…") }
        }
        out.videos = videos.sorted { $0.size > $1.size }

        // Photos
        let imageFetch = PHAsset.fetchAssets(with: .image, options: byDate)
        var assets: [PHAsset] = []
        assets.reserveCapacity(imageFetch.count)
        imageFetch.enumerateObjects { a, _, _ in assets.append(a) }
        var shots: [PhotoItem] = []
        var regular: [(PHAsset, Int64)] = []
        for (i, asset) in assets.enumerated() {
            if control.cancelled { break }
            let (size, _) = fileSize(of: asset)
            if asset.mediaSubtypes.contains(.photoScreenshot) {
                shots.append(PhotoItem(asset: asset, size: size))
            } else {
                regular.append((asset, size))
            }
            if i % 100 == 0 { progress(0.1 + 0.1 * Double(i) / Double(max(assets.count, 1)), "Measuring photos \(i)/\(assets.count)…") }
        }
        out.screenshots = (shots + recordings).sorted { $0.size > $1.size }

        // Fingerprints: one 256 px thumbnail per photo -> dHash + sharpness
        let n = regular.count
        let buffer = FingerprintBuffer(count: n)
        let regularAssets = regular.map { $0.0 }
        let chunk = 64
        var start = 0
        while start < n, !control.cancelled {
            let end = min(start + chunk, n)
            let base = start
            DispatchQueue.concurrentPerform(iterations: end - base) { k in
                let idx = base + k
                guard let gray = thumbnailGray(regularAssets[idx]) else { return }
                buffer.set(idx, hash: PerceptualHash.dHash(gray), sharpness: Sharpness.laplacianVariance(gray))
            }
            progress(0.2 + 0.75 * Double(end) / Double(max(n, 1)), "Comparing photos \(end)/\(n)…")
            start = end
        }
        let hashes = buffer.hashes
        let sharpness = buffer.sharpness

        var fingerprints: [PhotoFingerprint] = []
        var itemsById: [String: PhotoItem] = [:]
        var blurry: [PhotoItem] = []
        for i in 0..<n {
            let (asset, size) = regular[i]
            let item = PhotoItem(asset: asset, size: size, sharpness: sharpness[i])
            itemsById[asset.localIdentifier] = item
            if let s = sharpness[i], s < Sharpness.defaultBlurThreshold * 2.5 { blurry.append(item) }
            if let h = hashes[i] {
                fingerprints.append(PhotoFingerprint(
                    id: asset.localIdentifier, hash: h,
                    pixelCount: asset.pixelWidth * asset.pixelHeight,
                    sharpness: sharpness[i] ?? 0, fileSize: size, date: asset.creationDate
                ))
            }
        }
        out.blurryCandidates = blurry
        progress(0.97, "Grouping look-alikes…")
        out.clusters = SimilarityClusterer.cluster(fingerprints, threshold: 8, exactThreshold: 2).compactMap { c in
            let items = c.members.compactMap { itemsById[$0.id] }
            return items.count > 1 ? PhotoCluster(items: items, isExact: c.isExactDuplicate) : nil
        }
        return out
    }

    nonisolated static func thumbnailGray(_ asset: PHAsset) -> GrayImage? {
        let opts = PHImageRequestOptions()
        opts.isSynchronous = true
        opts.deliveryMode = .highQualityFormat
        opts.resizeMode = .fast
        opts.isNetworkAccessAllowed = false
        var result: UIImage?
        PHImageManager.default().requestImage(for: asset, targetSize: CGSize(width: 256, height: 256), contentMode: .aspectFit, options: opts) { img, _ in
            result = img
        }
        guard let cg = result?.cgImage else { return nil }
        return grayImage(from: cg, maxSide: 256)
    }

    nonisolated static func grayImage(from cg: CGImage, maxSide: Int) -> GrayImage? {
        let scale = min(1, Double(maxSide) / Double(max(cg.width, cg.height)))
        let w = max(9, Int(Double(cg.width) * scale))
        let h = max(8, Int(Double(cg.height) * scale))
        var pixels = [UInt8](repeating: 0, count: w * h)
        let ok: Bool = pixels.withUnsafeMutableBytes { buf in
            guard let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            ctx.interpolationQuality = .medium
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        return ok ? GrayImage(width: w, height: h, pixels: pixels) : nil
    }

    // MARK: - Deleting

    func delete(_ items: [PhotoItem]) async {
        guard !items.isEmpty else { return }
        let assets = items.map(\.asset) as NSArray
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(assets)
            }
            let ids = Set(items.map(\.id))
            videos.removeAll { ids.contains($0.id) }
            screenshots.removeAll { ids.contains($0.id) }
            blurryCandidates.removeAll { ids.contains($0.id) }
            clusters = clusters.compactMap { c in
                let left = c.items.filter { !ids.contains($0.id) }
                return left.count > 1 ? PhotoCluster(items: left, isExact: c.isExact) : nil
            }
            lastFreed = items.reduce(0) { $0 + $1.size }
        } catch {
            // User tapped "Don't Allow" in the iOS dialog, or PhotoKit refused.
            errorMessage = "Nothing was deleted. (\(error.localizedDescription))"
        }
    }
}

final class ScanControl: @unchecked Sendable {
    private let lock = NSLock()
    private var _cancelled = false
    var cancelled: Bool {
        get { lock.lock(); defer { lock.unlock() }; return _cancelled }
        set { lock.lock(); _cancelled = newValue; lock.unlock() }
    }
}

final class FingerprintBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private(set) var hashes: [UInt64?]
    private(set) var sharpness: [Double?]
    init(count: Int) {
        hashes = Array(repeating: nil, count: count)
        sharpness = Array(repeating: nil, count: count)
    }
    func set(_ i: Int, hash: UInt64, sharpness s: Double) {
        lock.lock(); hashes[i] = hash; sharpness[i] = s; lock.unlock()
    }
}
