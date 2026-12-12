import Foundation

struct DeviceStorage {
    var total: Int64
    var available: Int64
    var used: Int64 { max(0, total - available) }
    var usedFraction: Double { total > 0 ? Double(used) / Double(total) : 0 }

    /// Same numbers iOS uses in Settings > General > iPhone Storage ("important usage" counts
    /// space iOS can purge on demand as available).
    static func current() -> DeviceStorage {
        let url = URL(fileURLWithPath: NSHomeDirectory())
        let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey]
        guard let v = try? url.resourceValues(forKeys: keys) else { return DeviceStorage(total: 0, available: 0) }
        let total = Int64(v.volumeTotalCapacity ?? 0)
        let important = v.volumeAvailableCapacityForImportantUsage ?? 0
        let available = important > 0 ? important : Int64(v.volumeAvailableCapacity ?? 0)
        return DeviceStorage(total: total, available: available)
    }
}
