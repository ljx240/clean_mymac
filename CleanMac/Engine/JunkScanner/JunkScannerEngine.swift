import Foundation
import AppKit

/// 垃圾扫描引擎 - 协调所有垃圾扫描器
actor JunkScannerEngine: JunkScanning {
    private let safetyGuard = SafetyGuard()
    private var isCancelled = false
    private let config: ScanConfiguration

    private let homeDirectory = FileManager.default.homeDirectoryForCurrentUser

    /// 初始化扫描引擎
    /// - Parameter config: 扫描配置参数
    init(config: ScanConfiguration = ScanConfiguration()) {
        self.config = config
    }

    /// 扫描所有垃圾类别
    func scanAll(
        progressHandler: @escaping @Sendable (ScanProgress) -> Void
    ) async -> [JunkScanResult] {
        isCancelled = false
        var allResults: [JunkScanResult] = []

        // 定义要扫描的目录和类别
        let scanTasks: [(URL, JunkCategory, String)] = [
            (homeDirectory.appendingPathComponent("Library/Caches"), .cache, "扫描用户缓存..."),
            (URL(fileURLWithPath: "/Library/Caches"), .cache, "扫描系统缓存..."),
            (homeDirectory.appendingPathComponent("Library/Logs"), .log, "扫描用户日志..."),
            (URL(fileURLWithPath: "/var/log"), .log, "扫描系统日志..."),
            (URL(fileURLWithPath: "/tmp"), .temp, "扫描临时文件..."),
            (URL(fileURLWithPath: "/private/var/tmp"), .temp, "扫描私有临时文件..."),
        ]

        // 并行扫描所有目录
        await withTaskGroup(of: [JunkScanResult].self) { group in
            for (directory, category, phase) in scanTasks {
                guard !isCancelled else { break }

                group.addTask { [self] in
                    progressHandler(ScanProgress(
                        phase: phase,
                        filesScanned: 0,
                        totalBytesFound: 0,
                        fractionComplete: Double(scanTasks.firstIndex(where: { $0.1 == category }) ?? 0) / Double(scanTasks.count),
                        currentDirectory: directory.path
                    ))
                    return await self.scanDirectory(directory, category: category)
                }
            }

            for await results in group {
                allResults.append(contentsOf: results)
            }
        }

        // 扫描损坏的偏好设置和旧备份（这两个可以并行）
        if !isCancelled {
            await withTaskGroup(of: [JunkScanResult].self) { group in
                group.addTask { [self] in
                    progressHandler(ScanProgress(
                        phase: "扫描偏好设置...",
                        filesScanned: 0,
                        totalBytesFound: 0,
                        fractionComplete: 0.7,
                        currentDirectory: homeDirectory.appendingPathComponent("Library/Preferences").path
                    ))
                    return await self.scanBrokenPreferences()
                }
                group.addTask { [self] in
                    progressHandler(ScanProgress(
                        phase: "扫描旧备份...",
                        filesScanned: 0,
                        totalBytesFound: 0,
                        fractionComplete: 0.85,
                        currentDirectory: homeDirectory.appendingPathComponent("Library/Application Support/MobileSync/Backup").path
                    ))
                    return await self.scanOldBackups()
                }
                for await results in group {
                    allResults.append(contentsOf: results)
                }
            }
        }

        // 扫描语言文件和通用二进制（并行）
        if !isCancelled {
            let langScanner = LanguageFileScanner()
            let binaryScanner = UniversalBinaryScanner()

            await withTaskGroup(of: [JunkScanResult].self) { group in
                if config.includeLanguageFiles {
                    group.addTask {
                        progressHandler(ScanProgress(phase: "扫描语言文件...", filesScanned: 0, totalBytesFound: 0, fractionComplete: 0.9, currentDirectory: ""))
                        return await langScanner.scan()
                    }
                }
                if config.includeUniversalBinarySlimming {
                    group.addTask {
                        progressHandler(ScanProgress(phase: "扫描通用二进制...", filesScanned: 0, totalBytesFound: 0, fractionComplete: 0.95, currentDirectory: ""))
                        return await binaryScanner.scan()
                    }
                }
                for await results in group {
                    allResults.append(contentsOf: results)
                }
            }
        }

        let totalBytes = allResults.reduce(0) { $0 + $1.sizeInBytes }
        progressHandler(ScanProgress(
            phase: "扫描完成",
            filesScanned: allResults.count,
            totalBytesFound: totalBytes,
            fractionComplete: 1.0,
            currentDirectory: ""
        ))

        return allResults
    }

    /// 取消扫描
    func cancel() {
        isCancelled = true
    }

    // MARK: - 私有扫描方法

    /// 扫描目录中的垃圾文件
    private func scanDirectory(_ directory: URL, category: JunkCategory) async -> [JunkScanResult] {
        var results: [JunkScanResult] = []

        guard FileManager.default.fileExists(atPath: directory.path) else {
            return []
        }

        let options = EnumerationOptions(
            includeHiddenFiles: true,
            includeSubdirectories: false
        )

        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey, .isDirectoryKey],
            options: []
        ) else {
            return []
        }

        for item in contents {
            guard !isCancelled else { break }

            guard let resourceValues = try? item.resourceValues(forKeys: [
                .fileSizeKey, .contentModificationDateKey, .isDirectoryKey
            ]) else {
                continue
            }

            let isDir = resourceValues.isDirectory ?? false
            let fileSize: UInt64
            let modDate = resourceValues.contentModificationDate

            if isDir {
                fileSize = await FileEnumerator.calculateDirectorySize(at: item)
            } else {
                fileSize = UInt64(resourceValues.fileSize ?? 0)
            }

            guard fileSize > 0 else { continue }

            let safetyLevel = safetyGuard.classifySafetyLevel(
                item,
                category: category,
                lastModified: modDate
            )

            let result = JunkScanResult(
                category: category,
                displayName: item.displayName,
                filePath: item,
                sizeInBytes: fileSize,
                lastModified: modDate,
                associatedAppName: extractAppName(from: item),
                safetyLevel: safetyLevel,
                isSelected: safetyLevel == .safe
            )

            results.append(result)
        }

        return results
    }

    /// 扫描损坏的偏好设置
    private func scanBrokenPreferences() async -> [JunkScanResult] {
        let prefsDir = homeDirectory.appendingPathComponent("Library/Preferences")
        var results: [JunkScanResult] = []

        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: prefsDir,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
            options: .skipsHiddenFiles
        ) else {
            return []
        }

        for item in contents {
            guard !isCancelled else { break }
            guard item.pathExtension == "plist" else { continue }

            let bundleID = item.deletingPathExtension().lastPathComponent

            // 跳过系统偏好设置
            if bundleID.hasPrefix("com.apple.") { continue }

            // 检查是否有对应的应用
            let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
            if appURL == nil {
                // 没有对应应用，可能是孤儿偏好设置
                let fileSize = UInt64((try? item.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
                let modDate = try? item.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate

                let result = JunkScanResult(
                    category: .brokenPreference,
                    displayName: "\(bundleID).plist",
                    filePath: item,
                    sizeInBytes: fileSize,
                    lastModified: modDate,
                    associatedAppName: bundleID,
                    safetyLevel: .requiresConfirmation,
                    isSelected: false
                )
                results.append(result)
            }
        }

        return results
    }

    /// 扫描旧 iOS 备份
    private func scanOldBackups() async -> [JunkScanResult] {
        let backupDir = homeDirectory.appendingPathComponent("Library/Application Support/MobileSync/Backup")
        var results: [JunkScanResult] = []

        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: backupDir,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: .skipsHiddenFiles
        ) else {
            return []
        }

        for item in contents {
            guard !isCancelled else { break }
            guard item.isDirectory else { continue }

            // 读取备份信息
            let infoPlist = item.appendingPathComponent("Info.plist")
            guard FileManager.default.fileExists(atPath: infoPlist.path) else { continue }

            let modDate = try? item.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate

            // 检查是否超过 180 天
            if let modDate = modDate, modDate.isOlderThan(days: 180) {
                let backupSize = await FileEnumerator.calculateDirectorySize(at: item)

                let result = JunkScanResult(
                    category: .oldBackup,
                    displayName: "iOS 备份 (\(modDate.shortDescription))",
                    filePath: item,
                    sizeInBytes: backupSize,
                    lastModified: modDate,
                    associatedAppName: nil,
                    safetyLevel: .caution,
                    isSelected: false
                )
                results.append(result)
            }
        }

        return results
    }

    /// 从路径提取应用名称
    private func extractAppName(from url: URL) -> String? {
        let path = url.path
        if let range = path.range(of: ".app/") {
            let appPath = path[path.startIndex..<range.upperBound]
            return URL(fileURLWithPath: String(appPath)).deletingPathExtension().lastPathComponent
        }
        return nil
    }
}
