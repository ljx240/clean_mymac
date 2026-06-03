import Foundation

/// 语言文件扫描器 - 扫描应用中未使用的本地化文件
actor LanguageFileScanner {
    private let fileEnumerator = FileEnumerator()

    /// 扫描所有应用中的未使用语言文件
    func scan() async -> [JunkScanResult] {
        var results: [JunkScanResult] = []

        // 获取用户首选语言
        let preferredLanguages = Locale.preferredLanguages.map { lang in
            // "zh-Hans-CN" -> "zh-Hans"
            let parts = lang.split(separator: "-")
            return parts.prefix(2).joined(separator: "-")
        }

        // 扫描 /Applications 中的应用
        let appDir = URL(fileURLWithPath: "/Applications")
        guard let apps = try? FileManager.default.contentsOfDirectory(
            at: appDir,
            includingPropertiesForKeys: nil,
            options: .skipsHiddenFiles
        ) else { return results }

        for app in apps where app.pathExtension == "app" {
            let lprojResults = await scanAppForUnusedLanguages(app, preferredLanguages: preferredLanguages)
            results.append(contentsOf: lprojResults)
        }

        return results
    }

    /// 扫描单个应用中的未使用语言文件
    private func scanAppForUnusedLanguages(_ appURL: URL, preferredLanguages: [String]) async -> [JunkScanResult] {
        var results: [JunkScanResult] = []

        let resourcesDir = appURL.appendingPathComponent("Contents/Resources")
        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: resourcesDir,
            includingPropertiesForKeys: [.fileSizeKey],
            options: .skipsHiddenFiles
        ) else { return results }

        // 始终保留的语言
        let alwaysKeep: Set<String> = ["Base", "en", "en.lproj"]

        for item in contents {
            let name = item.lastPathComponent

            // 只处理 .lproj 目录
            guard name.hasSuffix(".lproj") else { continue }

            let langCode = name.replacingOccurrences(of: ".lproj", with: "")

            // 跳过始终保留的语言
            if alwaysKeep.contains(langCode) || alwaysKeep.contains(name) { continue }

            // 检查是否是用户首选语言
            let isPreferred = preferredLanguages.contains { preferred in
                preferred.hasPrefix(langCode) || langCode.hasPrefix(preferred)
            }

            if !isPreferred {
                // 计算目录大小
                var dirSize: UInt64 = 0
                if let enumerator = FileManager.default.enumerator(
                    at: item,
                    includingPropertiesForKeys: [.fileSizeKey],
                    options: .skipsHiddenFiles
                ) {
                    for case let fileURL as URL in enumerator {
                        dirSize += UInt64((try? fileURL.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
                    }
                }

                if dirSize > 0 {
                    let appName = appURL.deletingPathExtension().lastPathComponent
                    let result = JunkScanResult(
                        category: .language,
                        displayName: "\(appName) - \(langCode)",
                        filePath: item,
                        sizeInBytes: dirSize,
                        lastModified: nil,
                        associatedAppName: appName,
                        safetyLevel: .caution,
                        isSelected: false
                    )
                    results.append(result)
                }
            }
        }

        return results
    }
}
