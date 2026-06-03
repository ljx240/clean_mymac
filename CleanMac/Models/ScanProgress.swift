import Foundation

/// 扫描进度状态
struct ScanProgress: Sendable {
    var phase: String
    var filesScanned: Int
    var totalBytesFound: UInt64
    var fractionComplete: Double  // 0.0 - 1.0
    var currentDirectory: String

    static let idle = ScanProgress(
        phase: "就绪",
        filesScanned: 0,
        totalBytesFound: 0,
        fractionComplete: 0,
        currentDirectory: ""
    )

    static let scanning = ScanProgress(
        phase: "扫描中...",
        filesScanned: 0,
        totalBytesFound: 0,
        fractionComplete: 0,
        currentDirectory: ""
    )
}
