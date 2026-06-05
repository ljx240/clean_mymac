import Foundation

/// Docker 清理 ViewModel
@MainActor
@Observable
final class DockerCleanerViewModel {
    // MARK: - 状态
    var isDockerInstalled = false
    var isDockerRunning = false
    var isLoading = false
    var selectedTab: DockerTab = .overview
    var selectedDetailTab: DockerDetailTab = .breakdown

    // MARK: - 数据
    var diskUsage: DockerDetailedDiskUsage?
    var vmBreakdown: VMDiskBreakdown?
    var detailedImages: [DetailedImage] = []
    var detailedContainers: [DetailedContainer] = []
    var detailedVolumes: [DetailedVolume] = []
    var detailedBuildCache: [DetailedBuildCacheEntry] = []
    var cleanupSuggestions: [CleanupSuggestion] = []
    var vmCompactSuggestion: VMDiskCompactSuggestion?

    // MARK: - 选中项
    var selectedImages: Set<String> = []
    var selectedContainers: Set<String> = []
    var selectedVolumes: Set<String> = []
    var selectedBuildCache: Set<String> = []

    // MARK: - 提示
    var alertMessage: String?
    var showAlert = false
    var cleanupResult: DockerCleanupResult?

    private let analyzer = DockerDiskAnalyzer()
    private let vmAnalyzer = DockerVMDiskAnalyzer()

    // MARK: - 加载数据

    /// 加载 Docker 信息
    func loadDockerInfo() async {
        isLoading = true

        isDockerInstalled = await isDockerInstalled()

        guard isDockerInstalled else {
            isLoading = false
            return
        }

        isDockerRunning = await isDockerRunning()

        guard isDockerRunning else {
            isLoading = false
            return
        }

        // 并行加载
        async let diskUsageTask = analyzer.getDetailedDiskUsage()
        async let vmBreakdownTask = vmAnalyzer.getVMDiskBreakdown()
        async let imagesTask = vmAnalyzer.getDetailedImages()
        async let containersTask = vmAnalyzer.getDetailedContainers()
        async let volumesTask = vmAnalyzer.getDetailedVolumes()
        async let buildCacheTask = vmAnalyzer.getDetailedBuildCache()
        async let suggestionsTask = vmAnalyzer.getCleanupSuggestions()
        async let compactTask = vmAnalyzer.getVMCompactSuggestion()

        diskUsage = await diskUsageTask
        vmBreakdown = await vmBreakdownTask
        detailedImages = await imagesTask
        detailedContainers = await containersTask
        detailedVolumes = await volumesTask
        detailedBuildCache = await buildCacheTask
        cleanupSuggestions = await suggestionsTask
        vmCompactSuggestion = await compactTask

        isLoading = false
    }

    // MARK: - 计算属性

    /// 总磁盘占用
    var totalDiskUsage: UInt64 {
        diskUsage?.totalRealDiskUsage ?? 0
    }

    /// 可回收空间
    var reclaimableSize: UInt64 {
        vmBreakdown?.totalReclaimable ?? 0
    }

    /// 悬空镜像数量
    var danglingImagesCount: Int {
        detailedImages.filter { $0.isDangling }.count
    }

    /// 停止的容器数量
    var stoppedContainersCount: Int {
        detailedContainers.filter { !$0.isRunning }.count
    }

    /// 未使用卷数量
    var unusedVolumesCount: Int {
        detailedVolumes.filter { !$0.isUsed }.count
    }

    // MARK: - 选择性清理

    /// 删除选中的镜像
    func removeSelectedImages() async {
        isLoading = true
        let result = await vmAnalyzer.removeImages(Array(selectedImages), force: true)
        alertMessage = "已删除 \(result.success) 个镜像，\(result.failed) 个失败"
        showAlert = true
        selectedImages.removeAll()
        await loadDockerInfo()
    }

    /// 删除选中的容器
    func removeSelectedContainers() async {
        isLoading = true
        let result = await vmAnalyzer.removeContainers(Array(selectedContainers), force: true)
        alertMessage = "已删除 \(result.success) 个容器，\(result.failed) 个失败"
        showAlert = true
        selectedContainers.removeAll()
        await loadDockerInfo()
    }

    /// 删除选中的卷
    func removeSelectedVolumes() async {
        isLoading = true
        let result = await vmAnalyzer.removeVolumes(Array(selectedVolumes))
        alertMessage = "已删除 \(result.success) 个卷，\(result.failed) 个失败"
        showAlert = true
        selectedVolumes.removeAll()
        await loadDockerInfo()
    }

    /// 删除选中的构建缓存
    func removeSelectedBuildCache() async {
        isLoading = true
        let result = await vmAnalyzer.removeBuildCache(Array(selectedBuildCache))
        alertMessage = "已删除 \(result.success) 个构建缓存，\(result.failed) 个失败"
        showAlert = true
        selectedBuildCache.removeAll()
        await loadDockerInfo()
    }

    // MARK: - 批量清理

    /// 清理悬空镜像
    func pruneDanglingImages() async {
        isLoading = true
        let result = await analyzer.pruneDanglingImages()
        cleanupResult = result
        showAlert = true
        await loadDockerInfo()
    }

    /// 清理停止的容器
    func pruneContainers() async {
        isLoading = true
        let result = await analyzer.pruneContainers()
        cleanupResult = result
        showAlert = true
        await loadDockerInfo()
    }

    /// 清理未使用的卷
    func pruneVolumes() async {
        isLoading = true
        let result = await analyzer.pruneVolumes()
        cleanupResult = result
        showAlert = true
        await loadDockerInfo()
    }

    /// 清理构建缓存
    func pruneBuildCache() async {
        isLoading = true
        let result = await analyzer.pruneBuildCache()
        cleanupResult = result
        showAlert = true
        await loadDockerInfo()
    }

    /// 清理容器日志
    func clearContainerLogs() async {
        isLoading = true
        let cleared = await analyzer.clearAllContainerLogs()
        alertMessage = "已清理容器日志，释放 \(FileSizeFormatter.string(fromBytes: cleared)) 空间"
        showAlert = true
        await loadDockerInfo()
    }

    /// 全面清理
    func systemPrune(includeVolumes: Bool = false) async {
        isLoading = true
        let result = await analyzer.pruneAll(includeVolumes: includeVolumes)
        cleanupResult = result
        showAlert = true
        await loadDockerInfo()
    }

    // MARK: - 私有方法

    private func isDockerInstalled() async -> Bool {
        FileManager.default.fileExists(atPath: "/usr/local/bin/docker") ||
        FileManager.default.fileExists(atPath: "/opt/homebrew/bin/docker")
    }

    private func isDockerRunning() async -> Bool {
        let result = await executeCommand("/usr/local/bin/docker info", timeout: 5)
        return result != nil
    }

    private func executeCommand(_ command: String, timeout: TimeInterval = 30) async -> String? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/bin/sh")
                process.arguments = ["-c", command]

                let pipe = Pipe()
                process.standardOutput = pipe
                process.standardError = pipe

                do {
                    try process.run()

                    let deadline = Date().addingTimeInterval(timeout)
                    while process.isRunning && Date() < deadline {
                        Thread.sleep(forTimeInterval: 0.1)
                    }

                    if process.isRunning {
                        process.terminate()
                        continuation.resume(returning: nil)
                        return
                    }

                    let data = pipe.fileHandleForReading.readDataToEndOfFile()
                    let output = String(data: data, encoding: .utf8)

                    continuation.resume(returning: process.terminationStatus == 0 ? output : nil)
                } catch {
                    continuation.resume(returning: nil)
                }
            }
        }
    }
}

// MARK: - Docker 标签页

enum DockerTab: String, CaseIterable, Identifiable {
    case overview
    case images
    case containers
    case volumes
    case suggestions

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .overview: return "概览"
        case .images: return "镜像"
        case .containers: return "容器"
        case .volumes: return "卷"
        case .suggestions: return "清理建议"
        }
    }

    var icon: String {
        switch self {
        case .overview: return "chart.pie"
        case .images: return "opticaldisc"
        case .containers: return "shippingbox"
        case .volumes: return "externaldrive"
        case .suggestions: return "lightbulb"
        }
    }
}

enum DockerDetailTab: String, CaseIterable, Identifiable {
    case breakdown
    case images
    case containers
    case volumes
    case buildCache

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .breakdown: return "分解"
        case .images: return "镜像"
        case .containers: return "容器"
        case .volumes: return "卷"
        case .buildCache: return "构建缓存"
        }
    }
}
