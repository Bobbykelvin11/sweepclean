import Foundation

public struct ScannedFile: Hashable, Identifiable {
    public let url: URL
    public let size: Int64
    public let modified: Date?
    public var id: String { url.path }
    public var name: String { url.lastPathComponent }

    public init(url: URL, size: Int64, modified: Date? = nil) {
        self.url = url; self.size = size; self.modified = modified
    }
}

public struct FileDuplicateGroup: Identifiable, Equatable {
    public let hash: String
    public let size: Int64
    /// First file is the one we keep.
    public let files: [ScannedFile]
    public var id: String { hash }
    public var extras: [ScannedFile] { Array(files.dropFirst()) }
    public var reclaimable: Int64 { size * Int64(files.count - 1) }
}

public enum DuplicateGrouper {
    /// Generic two-stage grouping: by size, then by content hash. Items with unique sizes are never hashed.
    public static func group<T>(_ items: [T], size: (T) -> Int64, hash: (T) -> String?) -> [(hash: String, size: Int64, items: [T])] {
        var bySize: [Int64: [T]] = [:]
        for item in items where size(item) > 0 { bySize[size(item), default: []].append(item) }
        var out: [(hash: String, size: Int64, items: [T])] = []
        for (s, same) in bySize where same.count > 1 {
            var byHash: [String: [T]] = [:]
            var order: [String] = []
            for item in same {
                guard let h = hash(item) else { continue }
                if byHash[h] == nil { order.append(h) }
                byHash[h, default: []].append(item)
            }
            for h in order { if let g = byHash[h], g.count > 1 { out.append((h, s, g)) } }
        }
        return out.sorted { ($0.size * Int64($0.items.count - 1), $0.hash) > ($1.size * Int64($1.items.count - 1), $1.hash) }
    }

    public static func fileGroups(_ files: [ScannedFile], hasher: (URL) -> String? = SHA256Hasher.hex(ofFileAt:)) -> [FileDuplicateGroup] {
        group(files, size: { $0.size }, hash: { hasher($0.url) }).map { g in
            let ordered = g.items.sorted { a, b in
                switch (a.modified, b.modified) {
                case let (x?, y?) where x != y: return x < y
                default: return (a.url.path.count, a.url.path) < (b.url.path.count, b.url.path)
                }
            }
            return FileDuplicateGroup(hash: g.hash, size: g.size, files: ordered)
        }
    }

    /// Recursively lists regular files under a folder (skips hidden files and packages' internals).
    public static func listFiles(in folder: URL) -> [ScannedFile] {
        let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey, .totalFileAllocatedSizeKey, .contentModificationDateKey]
        guard let e = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]) else { return [] }
        var out: [ScannedFile] = []
        for case let url as URL in e {
            guard let v = try? url.resourceValues(forKeys: Set(keys)), v.isRegularFile == true else { continue }
            let size = Int64(v.fileSize ?? v.totalFileAllocatedSize ?? 0)
            out.append(ScannedFile(url: url, size: size, modified: v.contentModificationDate))
        }
        return out
    }
}
