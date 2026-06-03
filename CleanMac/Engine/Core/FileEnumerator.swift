import Foundation

/// 文件枚举配置
struct EnumerationOptions: Sendable {
    var includeHiddenFiles: Bool = false
    var includeSubdirectories: Bool = true
    var maxDepth: Int = 10
    var fileExtensions: Set<String>? = nil
    var minimumSize: UInt64 = 0
    var maximumSize: UInt64 = UInt64.max
    var olderThan: Date? = nil
    var excludedPaths: Set<String> = []
}

/// 高性能并发目录遍历器
///
/// 使用 TaskGroup 实现并行目录遍历，针对 Apple Silicon 优化。
/// 核心策略：
/// 1. 非递归：先列子目录，再并行处理
/// 2. 批量元数据读取：URL.resourceValues 替代逐个 stat
/// 3. 并发控制：并发数 = CPU 核心数
/// 4. 符号链接安全检查：防止符号链接攻击
struct FileEnumerator {

    /// 并行枚举目录中的文件（非递归，手动控制并发）
    static func enumerateDirectory(
        at url: URL,
        options: EnumerationOptions = EnumerationOptions(),
        progress: (@Sendable (Int, UInt64) -> Void)? = nil
    ) async -> [URL] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }

        let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey, .isDirectoryKey, .isSymbolicLinkKey]

        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: keys,
            options: options.includeHiddenFiles ? [] : .skipsHiddenFiles
        ) else { return [] }

        var files: [URL] = []
        var subdirectories: [URL] = []

        for item in contents {
            // 一次性读取所有需要的 resourceValues，避免多次系统调用
            guard let resourceValues = try? item.resourceValues(forKeys: [
                .isDirectoryKey, .fileSizeKey, .contentModificationDateKey, .isSymbolicLinkKey
            ]) else { continue }

            // 跳过符号链接（防止符号链接攻击）
            if resourceValues.isSymbolicLink == true { continue }

            if options.excludedPaths.contains(where: { item.path.hasPrefix($0) }) {
                continue
            }

            if resourceValues.isDirectory == true {
                subdirectories.append(item)
            } else {
                let fileSize = UInt64(resourceValues.fileSize ?? 0)
                if shouldIncludeFile(url: item, size: fileSize, options: options) {
                    files.append(item)
                    progress?(files.count, files.reduce(0) { $0 + ($1.fileSize) })
                }
            }
        }

        // 并行处理子目录
        if options.includeSubdirectories && !subdirectories.isEmpty {
            let maxConcurrency = ProcessInfo.processInfo.activeProcessorCount
            let chunkSize = max(1, subdirectories.count / maxConcurrency)
            let chunks = subdirectories.chunked(into: chunkSize)

            await withTaskGroup(of: [URL].self) { group in
                for chunk in chunks {
                    group.addTask {
                        var chunkResults: [URL] = []
                        for subdir in chunk {
                            let results = await enumerateDirectory(at: subdir, options: options, progress: progress)
                            chunkResults.append(contentsOf: results)
                        }
                        return chunkResults
                    }
                }
                for await result in group {
                    files.append(contentsOf: result)
                }
            }
        }

        return files
    }

    /// 并行计算目录大小
    static func calculateDirectorySize(at url: URL) async -> UInt64 {
        let keys: [URLResourceKey] = [.fileSizeKey, .isDirectoryKey, .isSymbolicLinkKey]

        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: keys,
            options: .skipsHiddenFiles
        ) else { return 0 }

        var totalSize: UInt64 = 0
        var subdirectories: [URL] = []

        for item in contents {
            // 跳过符号链接
            if let isSymlink = try? item.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink, isSymlink {
                continue
            }

            if let isDir = try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory, isDir {
                subdirectories.append(item)
            } else if let size = try? item.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                totalSize += UInt64(size)
            }
        }

        // 并行计算子目录大小
        if !subdirectories.isEmpty {
            await withTaskGroup(of: UInt64.self) { group in
                for subdir in subdirectories {
                    group.addTask {
                        await calculateDirectorySize(at: subdir)
                    }
                }
                for await size in group {
                    totalSize += size
                }
            }
        }

        return totalSize
    }

    // MARK: - 私有方法

    private static func shouldIncludeFile(url: URL, size: UInt64, options: EnumerationOptions) -> Bool {
        // 大小过滤
        if size < options.minimumSize || size > options.maximumSize { return false }

        // 年龄过滤
        if let olderThan = options.olderThan, let modDate = url.modificationDate, modDate > olderThan { return false }

        // 扩展名过滤
        if let extensions = options.fileExtensions, !extensions.contains(url.pathExtension.lowercased()) { return false }

        return true
    }
}

// MARK: - Array 扩展

extension Array {
    /// 将数组分割成指定大小的块
    /// - Parameter size: 每个块的大小
    /// - Returns: 分割后的二维数组
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}
