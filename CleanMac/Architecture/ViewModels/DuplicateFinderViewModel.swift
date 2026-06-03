import Foundation
import CryptoKit

/// 重复文件查找 ViewModel
@MainActor
@Observable
final class DuplicateFinderViewModel {
    var duplicateGroups: [DuplicateGroup] = []
    var largeFiles: [(URL, UInt64)] = []
    var isScanning = false
    var hasScanned = false
    var progress: ScanProgress = .idle

    // 扫描配置
    var minimumSizeMB: Double = 10
    var scanScope: ScanScope = .home

    /// 依赖注入初始化
    init() {
        // 使用默认依赖
    }

    /// 总浪费空间
    var totalWastedSpace: UInt64 {
        duplicateGroups.reduce(0) { $0 + $1.totalWastedSpace }
    }

    /// 选中数量
    var selectedCount: Int {
        duplicateGroups.reduce(0) { count, group in
            count + group.files.filter { $0.isMarkedForDeletion }.count
        }
    }

    /// 选中的浪费空间
    var selectedWastedSpace: UInt64 {
        duplicateGroups.reduce(0) { total, group in
            total + group.files.filter { $0.isMarkedForDeletion }.reduce(0) { $0 + $1.sizeInBytes }
        }
    }

    /// 开始扫描
    func startScan() async {
        isScanning = true
        hasScanned = false
        duplicateGroups = []

        let minSize = UInt64(minimumSizeMB * 1024 * 1024)
        let directories = scanDirectories()

        progress = ScanProgress(
            phase: "正在扫描文件...",
            filesScanned: 0,
            totalBytesFound: 0,
            fractionComplete: 0,
            currentDirectory: ""
        )

        // Phase 1: 收集所有文件并按大小分组
        var sizeGroups: [UInt64: [URL]] = [:]
        var filesScanned = 0

        for directory in directories {
            let options = EnumerationOptions(
                includeHiddenFiles: false,
                minimumSize: minSize
            )

            let files = await FileEnumerator.enumerateDirectory(at: directory, options: options) { count, bytes in
                filesScanned += count
            }

            for file in files {
                let size = file.fileSize
                if size >= minSize {
                    sizeGroups[size, default: []].append(file)
                }
            }
        }

        // Phase 2: 对大小相同的文件进行并行部分哈希（有界并发）
        progress = ScanProgress(
            phase: "正在分析重复文件...",
            filesScanned: filesScanned,
            totalBytesFound: 0,
            fractionComplete: 0.3,
            currentDirectory: ""
        )
        var partialHashGroups: [String: [URL]] = [:]
        let maxConcurrency = ProcessInfo.processInfo.activeProcessorCount * 2

        // 分批处理，每批最多 maxConcurrency 个文件
        let phase2Files = sizeGroups.filter { $0.value.count >= 2 }.flatMap { size, urls in
            urls.map { (size, $0) }
        }

        for batch in phase2Files.chunked(into: maxConcurrency) {
            await withTaskGroup(of: (String, URL).self) { group in
                for (size, url) in batch {
                    group.addTask {
                        let hash = (try? await FileHasher().hash(url, partial: true)) ?? ""
                        return ("\(size)_\(hash)", url)
                    }
                }
                for await (key, url) in group {
                    if !key.isEmpty {
                        partialHashGroups[key, default: []].append(url)
                    }
                }
            }
        }

        // Phase 3: 对部分哈希相同的文件进行并行完整哈希（有界并发）
        progress = ScanProgress(
            phase: "正在验证重复文件...",
            filesScanned: filesScanned,
            totalBytesFound: 0,
            fractionComplete: 0.6,
            currentDirectory: ""
        )
        var fullHashGroups: [String: [URL]] = [:]
        let phase3Files = partialHashGroups.filter { $0.value.count >= 2 }.flatMap { _, urls in urls }

        for batch in phase3Files.chunked(into: maxConcurrency) {
            await withTaskGroup(of: (String, URL).self) { group in
                for url in batch {
                    group.addTask {
                        let hash = (try? await FileHasher().hash(url, partial: false)) ?? ""
                        return (hash, url)
                    }
                }
                for await (key, url) in group {
                    if !key.isEmpty {
                        fullHashGroups[key, default: []].append(url)
                    }
                }
            }
        }

        // 构建重复组
        var groups: [DuplicateGroup] = []

        for (hash, urls) in fullHashGroups where urls.count >= 2 {
            let files = urls.compactMap { url -> DuplicateFile? in
                let size = url.fileSize
                let modDate = url.modificationDate ?? Date()
                let createDate = url.creationDate

                return DuplicateFile(
                    path: url,
                    sizeInBytes: size,
                    lastModified: modDate,
                    creationDate: createDate,
                    isMarkedForDeletion: false
                )
            }

            if files.count >= 2 {
                let group = DuplicateGroup(
                    fileHash: hash,
                    fileSize: files.first?.sizeInBytes ?? 0,
                    files: files
                )
                groups.append(group)
            }
        }

        // 按浪费空间排序
        groups.sort { $0.totalWastedSpace > $1.totalWastedSpace }

        duplicateGroups = groups
        isScanning = false
        hasScanned = true

        progress = ScanProgress(
            phase: "扫描完成",
            filesScanned: filesScanned,
            totalBytesFound: totalWastedSpace,
            fractionComplete: 1.0,
            currentDirectory: ""
        )
    }

    /// 智能选择（保留最新文件）
    func autoSelectDuplicates() {
        for i in duplicateGroups.indices {
            let group = duplicateGroups[i]
            for j in group.files.indices {
                duplicateGroups[i].files[j].isMarkedForDeletion = j != group.recommendedKeepIndex
            }
        }
    }

    /// 切换文件选中状态
    func toggleFileSelection(groupID: UUID, fileID: UUID) {
        guard let groupIndex = duplicateGroups.firstIndex(where: { $0.id == groupID }),
              let fileIndex = duplicateGroups[groupIndex].files.firstIndex(where: { $0.id == fileID }) else {
            return
        }
        duplicateGroups[groupIndex].files[fileIndex].isMarkedForDeletion.toggle()
    }

    /// 删除选中的重复文件
    func deleteSelected() async {
        var filesToDelete: [URL] = []

        for group in duplicateGroups {
            for file in group.files where file.isMarkedForDeletion {
                filesToDelete.append(file.path)
            }
        }

        for url in filesToDelete {
            do {
                try await FileManager.default.trashItem(at: url, resultingItemURL: nil)
            } catch {
                print("无法删除: \(url.path) - \(error)")
            }
        }

        // 更新列表
        let deletedPaths = Set(filesToDelete)
        for i in duplicateGroups.indices {
            duplicateGroups[i].files.removeAll { deletedPaths.contains($0.path) }
        }
        duplicateGroups.removeAll { $0.files.count < 2 }
    }

    // MARK: - 私有方法

    private func scanDirectories() -> [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser

        switch scanScope {
        case .home:
            return [home]
        case .applications:
            return [URL(fileURLWithPath: "/Applications")]
        case .custom:
            return [home]
        }
    }
}

/// 文件哈希计算器
struct FileHasher: FileHashing, Sendable {
    private let bufferSize = 262144  // 256KB（优化：更大的缓冲区减少系统调用）

    /// 计算文件哈希
    func hash(_ url: URL, partial: Bool = false) async throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        var hasher = SHA256()

        if partial {
            // 哈希首尾各 4KB
            let headData = try handle.read(upToCount: 4096) ?? Data()
            hasher.update(data: headData)

            let fileSize = url.fileSize
            if fileSize > 4096 {
                try handle.seek(toOffset: max(0, fileSize - 4096))
                let tailData = try handle.read(upToCount: 4096) ?? Data()
                hasher.update(data: tailData)
            }
        } else {
            // 流式哈希完整文件
            while let chunk = try handle.read(upToCount: bufferSize), !chunk.isEmpty {
                hasher.update(data: chunk)
                try Task.checkCancellation()
            }
        }

        return hasher.finalize().compactMap { String(format: "%02x", $0) }.joined()
    }
}
