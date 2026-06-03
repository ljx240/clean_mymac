import Foundation

/// 系统垃圾清理 ViewModel
@MainActor
@Observable
final class JunkCleanerViewModel {
    var results: [JunkScanResult] = []
    var progress: ScanProgress = .idle
    var isScanning = false
    var hasScanned = false
    var selectedCategories: Set<JunkCategory> = Set(JunkCategory.allCases)

    /// 待用户确认的危险项
    var pendingDangerousItems: [JunkScanResult] = []
    /// 是否显示危险项确认弹窗
    var showDangerousAlert = false

    private let scanner: any JunkScanning
    private let safetyGuard: SafetyGuard

    /// 依赖注入初始化
    init(scanner: any JunkScanning = JunkScannerEngine(), safetyGuard: SafetyGuard = SafetyGuard()) {
        self.scanner = scanner
        self.safetyGuard = safetyGuard
    }

    /// 选中的结果
    var selectedResults: [JunkScanResult] {
        results.filter { $0.isSelected }
    }

    /// 选中项总大小
    var selectedSize: UInt64 {
        selectedResults.reduce(0) { $0 + $1.sizeInBytes }
    }

    /// 按类别分组的结果
    var groupedResults: [JunkCategory: [JunkScanResult]] {
        Dictionary(grouping: results, by: { $0.category })
    }

    /// 开始扫描
    func startScan() async {
        isScanning = true
        hasScanned = false
        results = []
        progress = .scanning

        let scanResults = await scanner.scanAll { [weak self] progress in
            Task { @MainActor in
                self?.progress = progress
            }
        }

        results = scanResults
        isScanning = false
        hasScanned = true
        progress = .idle
    }

    /// 取消扫描
    func cancelScan() {
        Task {
            await scanner.cancel()
        }
        isScanning = false
    }

    /// 全选/取消全选
    func toggleSelectAll() {
        let allSelected = results.allSatisfy { $0.isSelected }
        for i in results.indices {
            results[i].isSelected = !allSelected
        }
    }

    /// 选择指定类别
    func selectCategory(_ category: JunkCategory, selected: Bool) {
        for i in results.indices {
            if results[i].category == category {
                results[i].isSelected = selected
            }
        }
    }

    /// 清理选中项
    func cleanSelected() async -> CleanupReport? {
        let itemsToClean = selectedResults
        guard !itemsToClean.isEmpty else { return nil }

        // 安全检查：分离危险项
        let (safeItems, dangerousItems) = safetyGuard.validateBeforeClean(itemsToClean)

        if !dangerousItems.isEmpty {
            // 有危险项，需要用户确认
            pendingDangerousItems = dangerousItems
            showDangerousAlert = true
            return nil
        }

        let diskMonitor = DiskSpaceMonitor()
        let diskBefore = diskMonitor.snapshot() ?? DiskUsage(
            totalBytes: 0, availableBytes: 0, usedBytes: 0,
            volumeName: "", volumeURL: URL(fileURLWithPath: "/")
        )

        let startTime = Date()

        // 执行清理
        for item in safeItems {
            do {
                try await FileManager.default.trashItem(at: item.filePath, resultingItemURL: nil)
            } catch {
                print("清理失败: \(item.filePath.path) - \(error)")
            }
        }

        let duration = Date().timeIntervalSince(startTime)
        let diskAfter = diskMonitor.snapshot() ?? diskBefore

        // 计算分类统计
        var categories: [JunkCategory: UInt64] = [:]
        for item in safeItems {
            categories[item.category, default: 0] += item.sizeInBytes
        }

        // 移除已清理的项
        let cleanedPaths = Set(safeItems.map { $0.filePath })
        results.removeAll { cleanedPaths.contains($0.filePath) }

        return CleanupReport(
            itemsCleaned: safeItems.count,
            bytesReclaimed: diskBefore.availableBytes > diskAfter.availableBytes
                ? 0 : diskAfter.availableBytes - diskBefore.availableBytes,
            diskBefore: diskBefore,
            diskAfter: diskAfter,
            duration: duration,
            categories: categories
        )
    }
}
