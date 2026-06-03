import Foundation

/// 并发扫描编排器
///
/// 协调多个扫描器并行执行，统一管理进度和结果。
actor ConcurrentScanner {
    private let safetyGuard = SafetyGuard()
    private var isCancelled = false

    /// 并行扫描多个目录
    func scan(
        directories: [URL],
        config: ScanConfiguration,
        analyzer: @escaping (URL, URLResourceValues) -> JunkScanResult?
    ) async -> [JunkScanResult] {
        isCancelled = false
        var allResults: [JunkScanResult] = []

        await withTaskGroup(of: [JunkScanResult].self) { group in
            for directory in directories {
                guard !isCancelled else { break }

                group.addTask { [self] in
                    await self.scanDirectory(directory, config: config, analyzer: analyzer)
                }
            }

            for await results in group {
                allResults.append(contentsOf: results)
            }
        }

        return allResults
    }

    /// 扫描单个目录
    private func scanDirectory(
        _ directory: URL,
        config: ScanConfiguration,
        analyzer: (URL, URLResourceValues) -> JunkScanResult?
    ) async -> [JunkScanResult] {
        var results: [JunkScanResult] = []

        let options = EnumerationOptions(
            includeHiddenFiles: true,
            includeSubdirectories: true,
            excludedPaths: config.excludedPaths
        )

        let files = await FileEnumerator.enumerateDirectory(at: directory, options: options)

        for fileURL in files {
            guard !isCancelled else { break }

            guard let resourceValues = try? fileURL.resourceValues(forKeys: [
                .fileSizeKey, .contentModificationDateKey, .isDirectoryKey
            ]) else {
                continue
            }

            if let result = analyzer(fileURL, resourceValues) {
                results.append(result)
            }
        }

        return results
    }

    /// 取消扫描
    func cancel() {
        isCancelled = true
    }
}
