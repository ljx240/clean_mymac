import Foundation

/// 扫描配置参数
struct ScanConfiguration: Sendable {
    /// 最小文件大小（字节）
    var minimumFileSize: UInt64 = 0
    /// 文件年龄阈值
    var ageThreshold: Date? = nil
    /// 目标目录
    var targetDirectories: [URL] = []
    /// 排除路径
    var excludedPaths: Set<String> = []
    /// 是否扫描系统垃圾
    var includeSystemJunk: Bool = true
    /// 是否扫描语言文件
    var includeLanguageFiles: Bool = true
    /// 是否扫描通用二进制
    var includeUniversalBinarySlimming: Bool = true
    /// 用户首选语言
    var preferredLanguages: [String] = []
    /// 最大并发数
    var maxConcurrency: Int = ProcessInfo.processInfo.activeProcessorCount
    /// 干运行模式（不实际删除）
    var dryRun: Bool = false
}
