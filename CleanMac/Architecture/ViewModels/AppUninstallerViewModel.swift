import Foundation
import AppKit

/// 应用排序选项
enum AppSortOption: String, CaseIterable, Identifiable {
    case name
    case size
    case lastUsed

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .name: return "名称"
        case .size: return "大小"
        case .lastUsed: return "最近使用"
        }
    }
}

/// 应用卸载 ViewModel
@MainActor
@Observable
final class AppUninstallerViewModel {
    var apps: [InstalledApp] = []
    var searchText = ""
    var sortOption: AppSortOption = .name
    var isLoading = false
    var selectedApp: InstalledApp?
    var errorMessage: String?
    var showSuccessAlert = false
    var successMessage = ""

    /// 过滤后的应用列表
    var filteredApps: [InstalledApp] {
        var result = apps

        if !searchText.isEmpty {
            result = result.filter {
                $0.displayName.localizedCaseInsensitiveContains(searchText) ||
                $0.id.localizedCaseInsensitiveContains(searchText)
            }
        }

        switch sortOption {
        case .name:
            result.sort { $0.displayName < $1.displayName }
        case .size:
            result.sort { $0.totalSize > $1.totalSize }
        case .lastUsed:
            result.sort { ($0.lastUsedDate ?? .distantPast) > ($1.lastUsedDate ?? .distantPast) }
        }

        return result
    }

    /// 加载已安装应用
    func loadInstalledApps() async {
        isLoading = true
        apps = []
        errorMessage = nil

        let loadedApps = await Task.detached(priority: .userInitiated) {
            await self.discoverApps()
        }.value

        apps = loadedApps
        isLoading = false
    }

    /// 清理应用缓存（不卸载应用）
    func cleanAppCache(_ app: InstalledApp) async -> UInt64 {
        var cleanedBytes: UInt64 = 0
        let homeDirectory = FileManager.default.homeDirectoryForCurrentUser

        // 只清理缓存和日志，不删除应用本身
        let cleanablePaths: [(String, String)] = [
            ("Library/Caches/\(app.id)", "缓存"),
            ("Library/Logs/\(app.id)", "日志"),
            ("Library/HTTPStorages/\(app.id)", "HTTP存储"),
        ]

        for (relativePath, _) in cleanablePaths {
            let url = homeDirectory.appendingPathComponent(relativePath)
            if FileManager.default.fileExists(atPath: url.path) {
                let size = calculateAppSize(of: url)
                do {
                    try FileManager.default.removeItem(at: url)
                    cleanedBytes += size
                } catch {
                    print("无法清理: \(url.path) - \(error)")
                }
            }
        }

        // 更新应用的关联文件列表
        if let index = apps.firstIndex(where: { $0.id == app.id }) {
            apps[index].associatedFiles.removeAll { file in
                file.fileType == .cache || file.fileType == .log || file.fileType == .httpStorage
            }
        }

        return cleanedBytes
    }

    /// 卸载应用（真正删除）
    func uninstallApp(_ app: InstalledApp) async throws {
        // 检查应用是否在运行
        if NSWorkspace.shared.runningApplications.contains(where: { $0.bundleIdentifier == app.id }) {
            throw UninstallError.appIsRunning(app.displayName)
        }

        // 先删除关联文件（用户目录下，有权限）
        for file in app.associatedFiles {
            do {
                try FileManager.default.removeItem(at: file.path)
            } catch {
                print("无法删除关联文件: \(file.path.path) - \(error)")
            }
        }

        // 删除应用本身 - 使用系统权限
        let appPath = app.installPath.path

        // 检查是否需要管理员权限
        if appPath.hasPrefix("/Applications/") {
            // 使用 AppleScript 请求管理员权限删除
            let success = await deleteWithAuthorization(appPath: appPath, appName: app.displayName)
            if !success {
                throw UninstallError.deleteFailed(app.displayName, "权限不足，请在系统弹窗中输入管理员密码")
            }
        } else {
            // 用户目录下的应用，直接删除
            do {
                try FileManager.default.removeItem(at: app.installPath)
            } catch {
                throw UninstallError.deleteFailed(app.displayName, error.localizedDescription)
            }
        }

        // 从列表中移除
        apps.removeAll { $0.id == app.id }

        successMessage = "已成功卸载 \(app.displayName)"
        showSuccessAlert = true
    }

    /// 使用系统权限删除应用
    private func deleteWithAuthorization(appPath: String, appName: String) async -> Bool {
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                // 使用 osascript 请求管理员权限
                let script = """
                do shell script "rm -rf '\(appPath)'" with administrator privileges
                """

                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                process.arguments = ["-e", script]

                let pipe = Pipe()
                process.standardOutput = pipe
                process.standardError = pipe

                do {
                    try process.run()
                    process.waitUntilExit()

                    if process.terminationStatus == 0 {
                        continuation.resume(returning: true)
                    } else {
                        let errorData = pipe.fileHandleForReading.readDataToEndOfFile()
                        let errorMessage = String(data: errorData, encoding: .utf8) ?? "未知错误"
                        print("删除失败: \(errorMessage)")

                        // 用户取消了授权对话框
                        if errorMessage.contains("User canceled") || errorMessage.contains("-128") {
                            continuation.resume(returning: false)
                        } else {
                            continuation.resume(returning: false)
                        }
                    }
                } catch {
                    print("执行失败: \(error)")
                    continuation.resume(returning: false)
                }
            }
        }
    }

    // MARK: - 私有方法

    private func discoverApps() async -> [InstalledApp] {
        var result: [InstalledApp] = []
        let homeDirectory = FileManager.default.homeDirectoryForCurrentUser

        let appURLs = findInstalledApps()

        for url in appURLs {
            guard let bundle = Bundle(url: url),
                  let bundleID = bundle.bundleIdentifier else { continue }

            let displayName = bundle.infoDictionary?["CFBundleDisplayName"] as? String
                ?? bundle.infoDictionary?["CFBundleName"] as? String
                ?? url.deletingPathExtension().lastPathComponent

            let version = bundle.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"

            let appSize = calculateAppSize(of: url)

            let associatedFiles = findAssociatedFiles(
                for: bundleID,
                appName: displayName,
                homeDirectory: homeDirectory
            )
            let associatedSize = associatedFiles.reduce(0) { $0 + $1.sizeInBytes }

            let lastUsed = (try? url.resourceValues(forKeys: [.contentAccessDateKey]))?.contentAccessDate

            let app = InstalledApp(
                id: bundleID,
                displayName: displayName,
                version: version,
                installPath: url,
                appSize: appSize,
                totalAssociatedSize: associatedSize,
                lastUsedDate: lastUsed,
                associatedFiles: associatedFiles,
                isSelected: false
            )
            result.append(app)
        }

        return result
    }

    private func findInstalledApps() -> [URL] {
        var appURLs: [URL] = []

        if let contents = try? FileManager.default.contentsOfDirectory(
            at: URL(fileURLWithPath: "/Applications"),
            includingPropertiesForKeys: nil,
            options: .skipsHiddenFiles
        ) {
            appURLs.append(contentsOf: contents.filter { $0.pathExtension == "app" })
        }

        let userApps = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications")
        if let contents = try? FileManager.default.contentsOfDirectory(
            at: userApps,
            includingPropertiesForKeys: nil,
            options: .skipsHiddenFiles
        ) {
            appURLs.append(contentsOf: contents.filter { $0.pathExtension == "app" })
        }

        return appURLs
    }

    private func calculateAppSize(of url: URL) -> UInt64 {
        var totalSize: UInt64 = 0

        if let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey],
            options: .skipsHiddenFiles
        ) {
            for case let fileURL as URL in enumerator {
                if let size = try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                    totalSize += UInt64(size)
                }
            }
        }

        return totalSize
    }

    private func findAssociatedFiles(for bundleID: String, appName: String, homeDirectory: URL) -> [AssociatedFile] {
        var files: [AssociatedFile] = []

        let searchPaths: [(String, AssociatedFileType)] = [
            ("Library/Preferences/\(bundleID).plist", .preference),
            ("Library/Caches/\(bundleID)", .cache),
            ("Library/Application Support/\(bundleID)", .support),
            ("Library/Containers/\(bundleID)", .container),
            ("Library/Saved Application State/\(bundleID).savedState", .savedState),
            ("Library/Logs/\(bundleID)", .log),
            ("Library/HTTPStorages/\(bundleID)", .httpStorage),
        ]

        for (relativePath, fileType) in searchPaths {
            let url = homeDirectory.appendingPathComponent(relativePath)
            if FileManager.default.fileExists(atPath: url.path) {
                var size: UInt64 = 0
                if url.hasDirectoryPath {
                    if let enumerator = FileManager.default.enumerator(
                        at: url,
                        includingPropertiesForKeys: [.fileSizeKey],
                        options: .skipsHiddenFiles
                    ) {
                        for case let fileURL as URL in enumerator {
                            if let fileSize = try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                                size += UInt64(fileSize)
                            }
                        }
                    }
                } else {
                    size = UInt64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
                }

                let safetyLevel: SafetyLevel = fileType == .preference ? .requiresConfirmation : .safe

                files.append(AssociatedFile(
                    id: UUID(),
                    path: url,
                    sizeInBytes: size,
                    fileType: fileType,
                    safetyLevel: safetyLevel,
                    isSelected: true
                ))
            }
        }

        return files
    }
}

/// 卸载错误
enum UninstallError: LocalizedError {
    case appIsRunning(String)
    case deleteFailed(String, String)

    var errorDescription: String? {
        switch self {
        case .appIsRunning(let name):
            return "\(name) 正在运行，请先退出应用"
        case .deleteFailed(let name, let reason):
            return "卸载 \(name) 失败: \(reason)"
        }
    }
}
