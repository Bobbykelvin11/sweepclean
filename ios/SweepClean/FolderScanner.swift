import Foundation

@MainActor
final class FolderScanner: ObservableObject {
    @Published var folderURL: URL?
    @Published var scanning = false
    @Published var status = ""
    @Published var files: [ScannedFile] = []
    @Published var groups: [FileDuplicateGroup] = []
    @Published var largeThresholdMB: Double = 25
    @Published var message: String?

    private var accessing: URL?

    var large: [ScannedFile] {
        let t = Int64(largeThresholdMB * 1_000_000)
        return files.filter { $0.size >= t }.sorted { $0.size > $1.size }
    }

    var totalBytes: Int64 { files.reduce(0) { $0 + $1.size } }
    var reclaimable: Int64 { groups.reduce(0) { $0 + $1.reclaimable } }

    func open(_ url: URL) {
        stopAccess()
        if url.startAccessingSecurityScopedResource() { accessing = url }
        folderURL = url
        rescan()
    }

    func rescan() {
        guard let url = folderURL, !scanning else { return }
        scanning = true
        status = "Listing files…"
        Task {
            let found = await Task.detached(priority: .userInitiated) { DuplicateGrouper.listFiles(in: url) }.value
            self.files = found
            self.status = "Checking \(found.count) files for exact duplicates…"
            let dups = await Task.detached(priority: .userInitiated) { DuplicateGrouper.fileGroups(found) }.value
            self.groups = dups
            self.scanning = false
            self.status = ""
        }
    }

    func delete(_ targets: [ScannedFile]) {
        var removed = Set<String>()
        var freed: Int64 = 0
        var failed = 0
        let coordinator = NSFileCoordinator()
        for f in targets {
            var err: NSError?
            var ok = false
            coordinator.coordinate(writingItemAt: f.url, options: .forDeleting, error: &err) { u in
                ok = (try? FileManager.default.removeItem(at: u)) != nil
            }
            if ok { removed.insert(f.id); freed += f.size } else { failed += 1 }
        }
        files.removeAll { removed.contains($0.id) }
        groups = groups.compactMap { g in
            let left = g.files.filter { !removed.contains($0.id) }
            return left.count > 1 ? FileDuplicateGroup(hash: g.hash, size: g.size, files: left) : nil
        }
        message = "Freed \(ByteFormat.string(freed))" + (failed > 0 ? " · \(failed) couldn't be deleted" : "")
    }

    private func stopAccess() {
        accessing?.stopAccessingSecurityScopedResource()
        accessing = nil
    }
}
