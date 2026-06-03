import Foundation

/// 清理报告
struct CleanupReport: Sendable {
    let itemsCleaned: Int
    let bytesReclaimed: UInt64
    let diskBefore: DiskUsage
    let diskAfter: DiskUsage
    let duration: TimeInterval
    let categories: [JunkCategory: UInt64]
}
