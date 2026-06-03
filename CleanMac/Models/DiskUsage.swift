import Foundation

/// 磁盘空间快照
struct DiskUsage: Sendable {
    let totalBytes: UInt64
    let availableBytes: UInt64
    let usedBytes: UInt64
    let volumeName: String
    let volumeURL: URL

    var usedPercentage: Double {
        guard totalBytes > 0 else { return 0 }
        return Double(usedBytes) / Double(totalBytes)
    }

    var availablePercentage: Double {
        guard totalBytes > 0 else { return 0 }
        return Double(availableBytes) / Double(totalBytes)
    }
}
