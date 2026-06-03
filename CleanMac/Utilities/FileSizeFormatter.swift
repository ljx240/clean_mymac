import Foundation

/// 文件大小格式化器
enum FileSizeFormatter {
    static let byteFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB, .useTB]
        formatter.countStyle = .file
        formatter.includesUnit = true
        formatter.isAdaptive = true
        return formatter
    }()

    /// 格式化字节数为人类可读字符串
    static func string(fromBytes bytes: UInt64) -> String {
        byteFormatter.string(fromByteCount: Int64(bytes))
    }

    /// 格式化字节数（带符号）
    static func string(fromBytes bytes: Int64) -> String {
        byteFormatter.string(fromByteCount: bytes)
    }

    /// 短格式（不带"字节"单位）
    static func shortString(fromBytes bytes: UInt64) -> String {
        if bytes == 0 { return "0 B" }

        let units = ["B", "KB", "MB", "GB", "TB"]
        let exp = min(Int(log(Double(bytes)) / log(1024)), units.count - 1)
        let value = Double(bytes) / pow(1024, Double(exp))

        if exp == 0 {
            return "\(bytes) B"
        } else {
            return String(format: "%.1f %@", value, units[exp])
        }
    }
}
