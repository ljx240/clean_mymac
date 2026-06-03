import Foundation
import AppKit

/// 应用发现引擎
struct AppDiscoveryEngine: AppDiscovering {
    private let homeDirectory = FileManager.default.homeDirectoryForCurrentUser

    func discoverInstalledApps() async -> [InstalledApp] {
        let appURLs = findInstalledApps()
        var loadedApps: [InstalledApp] = []

        for url in appURLs {
            guard let bundle = Bundle(url: url),
                  let bundleID = bundle.bundleIdentifier else { continue }

            let displayName = bundle.infoDictionary?["CFBundleDisplayName"] as? String
                ?? bundle.infoDictionary?["CFBundleName"] as? String
                ?? url.deletingPathExtension().lastPathComponent

            let version = bundle.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
            let appSize = calculateSize(of: url)
            let associatedFiles = findAssociatedFiles(for: bundleID, appName: displayName)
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
            loadedApps.append(app)
        }

        return loadedApps
    }

    func findAssociatedFiles(for bundleID: String, appName: String) -> [AssociatedFile] {
        var files: [AssociatedFile] = []

        let searchPaths: [(String, AssociatedFileType)] = [
            ("Library/Preferences/\(bundleID).plist", .preference),
            ("Library/Caches/\(bundleID)", .cache),
            ("Library/Application Support/\(bundleID)", .support),
            ("Library/Application Support/\(appName)", .support),
            ("Library/Containers/\(bundleID)", .container),
            ("Library/Saved Application State/\(bundleID).savedState", .savedState),
            ("Library/Logs/\(bundleID)", .log),
            ("Library/HTTPStorages/\(bundleID)", .httpStorage),
            ("Library/Cookies/\(bundleID).binarycookies", .cookie),
            ("Library/LaunchAgents", .launchAgent),
            ("Library/Group Containers", .groupContainer),
        ]

        for (relativePath, fileType) in searchPaths {
            let url = homeDirectory.appendingPathComponent(relativePath)
            if FileManager.default.fileExists(atPath: url.path) {
                let size = calculateSize(of: url)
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

    func calculateSize(of url: URL) -> UInt64 {
        var totalSize: UInt64 = 0

        if url.pathExtension == "app" || url.hasDirectoryPath {
            if let enumerator = FileManager.default.enumerator(
                at: url,
                includingPropertiesForKeys: [.fileSizeKey],
                options: .skipsHiddenFiles
            ) {
                for case let fileURL as URL in enumerator {
                    totalSize += UInt64((try? fileURL.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
                }
            }
        } else {
            totalSize = UInt64((try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
        }

        return totalSize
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

        let userApps = homeDirectory.appendingPathComponent("Applications")
        if let contents = try? FileManager.default.contentsOfDirectory(
            at: userApps,
            includingPropertiesForKeys: nil,
            options: .skipsHiddenFiles
        ) {
            appURLs.append(contentsOf: contents.filter { $0.pathExtension == "app" })
        }

        return appURLs
    }
}
