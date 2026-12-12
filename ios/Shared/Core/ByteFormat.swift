import Foundation

/// Human-readable sizes, decimal units like iOS Settings > General > iPhone Storage.
public enum ByteFormat {
    private static let units = ["KB", "MB", "GB", "TB", "PB"]

    public static func string(_ bytes: Int64) -> String {
        if bytes < 0 { return "-" + string(-bytes) }
        if bytes < 1000 { return "\(bytes) B" }
        var value = Double(bytes) / 1000
        var index = 0
        while value >= 1000, index < units.count - 1 {
            value /= 1000
            index += 1
        }
        if value >= 100 || value == value.rounded() {
            return String(format: "%.0f %@", value, units[index])
        }
        return String(format: "%.1f %@", value, units[index])
    }
}
