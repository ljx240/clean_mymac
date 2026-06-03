import Foundation

// MARK: - 核心扫描协议

/// 垃圾扫描协议
protocol JunkScanning: Sendable {
    func scanAll(progressHandler: @escaping @Sendable (ScanProgress) -> Void) async -> [JunkScanResult]
    func cancel() async
}

/// 重复文件查找协议
protocol DuplicateFinding: Sendable {
    func findLargeFiles(in directories: [URL], minimumSize: UInt64) async -> [(URL, UInt64)]
    func findDuplicates(in directories: [URL], minimumSize: UInt64, progressHandler: @escaping @Sendable (ScanProgress) -> Void) async -> [DuplicateGroup]
    func cancel() async
}

/// 磁盘分析协议
protocol DiskAnalyzing: Sendable {
    func calculateSizes(root: URL, maxDepth: Int, progressHandler: @escaping @Sendable (Int, UInt64) -> Void) async -> DirectoryNode
}

/// 应用发现协议
protocol AppDiscovering: Sendable {
    func discoverInstalledApps() async -> [InstalledApp]
    func findAssociatedFiles(for bundleID: String, appName: String) -> [AssociatedFile]
    func calculateSize(of url: URL) -> UInt64
}

// MARK: - 文件哈希协议

protocol FileHashing: Sendable {
    func hash(_ url: URL, partial: Bool) async throws -> String
}
