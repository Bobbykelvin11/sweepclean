import Foundation

/// Difference hash (dHash): shrink to 9x8, compare each pixel with its right neighbour -> 64 bits.
/// Robust to resizing, recompression and small brightness changes, so it finds re-saved and burst shots.
public enum PerceptualHash {
    public static func dHash(_ image: GrayImage) -> UInt64 {
        let small = image.resized(width: 9, height: 8)
        var hash: UInt64 = 0
        var bit: UInt64 = 0
        for y in 0..<8 {
            for x in 0..<8 {
                if small[x, y] > small[x + 1, y] { hash |= (1 << bit) }
                bit += 1
            }
        }
        return hash
    }

    @inline(__always) public static func distance(_ a: UInt64, _ b: UInt64) -> Int { (a ^ b).nonzeroBitCount }
}

/// A photo for similarity clustering.
public struct PhotoFingerprint: Equatable {
    public let id: String
    public let hash: UInt64
    public let pixelCount: Int
    public let sharpness: Double
    public let fileSize: Int64
    public let date: Date?

    public init(id: String, hash: UInt64, pixelCount: Int, sharpness: Double, fileSize: Int64 = 0, date: Date? = nil) {
        self.id = id; self.hash = hash; self.pixelCount = pixelCount
        self.sharpness = sharpness; self.fileSize = fileSize; self.date = date
    }
}

public struct SimilarCluster: Equatable {
    /// Best copy first (kept), the rest are pre-selected for deletion.
    public let members: [PhotoFingerprint]
    public let isExactDuplicate: Bool
    public var keeper: PhotoFingerprint { members[0] }
    public var extras: [PhotoFingerprint] { Array(members.dropFirst()) }
}

public enum SimilarityClusterer {
    /// Distance <= exactThreshold counts as a duplicate, <= threshold as similar.
    public static func cluster(_ photos: [PhotoFingerprint], threshold: Int = 8, exactThreshold: Int = 2) -> [SimilarCluster] {
        let n = photos.count
        guard n > 1 else { return [] }
        var parent = Array(0..<n)
        func find(_ i: Int) -> Int {
            var i = i
            while parent[i] != i { parent[i] = parent[parent[i]]; i = parent[i] }
            return i
        }
        let hashes = photos.map { $0.hash }
        for i in 0..<n {
            let hi = hashes[i]
            for j in (i + 1)..<n where PerceptualHash.distance(hi, hashes[j]) <= threshold {
                let a = find(i), b = find(j)
                if a != b { parent[b] = a }
            }
        }
        var groups: [Int: [Int]] = [:]
        for i in 0..<n { groups[find(i), default: []].append(i) }
        var clusters: [SimilarCluster] = []
        for (_, idx) in groups where idx.count > 1 {
            let members = idx.map { photos[$0] }.sorted(by: isBetter)
            var worst = 0
            for a in idx { for b in idx where b > a { worst = max(worst, PerceptualHash.distance(hashes[a], hashes[b])) } }
            clusters.append(SimilarCluster(members: members, isExactDuplicate: worst <= exactThreshold))
        }
        return clusters.sorted { a, b in
            if a.members.count != b.members.count { return a.members.count > b.members.count }
            return a.keeper.id < b.keeper.id
        }
    }

    /// Keep the largest (most pixels), then sharpest, then biggest file, then oldest copy.
    public static func isBetter(_ a: PhotoFingerprint, _ b: PhotoFingerprint) -> Bool {
        if a.pixelCount != b.pixelCount { return a.pixelCount > b.pixelCount }
        if abs(a.sharpness - b.sharpness) > 1e-9 { return a.sharpness > b.sharpness }
        if a.fileSize != b.fileSize { return a.fileSize > b.fileSize }
        switch (a.date, b.date) {
        case let (x?, y?) where x != y: return x < y
        default: return a.id < b.id
        }
    }
}
