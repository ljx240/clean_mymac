import Foundation

/// 通用二进制扫描器 - 检测可瘦身的 Universal Binary
actor UniversalBinaryScanner {
    private let fileEnumerator = FileEnumerator()

    /// 扫描所有可瘦身的通用二进制
    func scan() async -> [JunkScanResult] {
        var results: [JunkScanResult] = []

        // 扫描 /Applications 中的应用
        let appDir = URL(fileURLWithPath: "/Applications")
        guard let apps = try? FileManager.default.contentsOfDirectory(
            at: appDir,
            includingPropertiesForKeys: nil,
            options: .skipsHiddenFiles
        ) else { return results }

        for app in apps where app.pathExtension == "app" {
            let binaryResults = await scanAppForUniversalBinary(app)
            results.append(contentsOf: binaryResults)
        }

        return results
    }

    /// 扫描单个应用中的通用二进制
    private func scanAppForUniversalBinary(_ appURL: URL) async -> [JunkScanResult] {
        var results: [JunkScanResult] = []

        let macosDir = appURL.appendingPathComponent("Contents/MacOS")
        guard let binaries = try? FileManager.default.contentsOfDirectory(
            at: macosDir,
            includingPropertiesForKeys: [.fileSizeKey],
            options: .skipsHiddenFiles
        ) else { return results }

        for binary in binaries {
            if let result = await checkUniversalBinary(binary) {
                results.append(result)
            }
        }

        return results
    }

    /// 检查单个二进制文件是否是可瘦身的通用二进制
    private func checkUniversalBinary(_ url: URL) async -> JunkScanResult? {
        // 使用 lipo -info 检查
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/lipo")
        process.arguments = ["-info", url.path]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        do {
            try process.run()
            process.waitUntilExit()

            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            guard let output = String(data: data, encoding: .utf8) else { return nil }

            // 检查是否包含 x86_64（Intel 架构）
            if output.contains("x86_64") && output.contains("arm64") {
                // 获取文件大小
                let fileSize = UInt64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)

                // 估算可节省的空间（Intel 切片约占 40-50%）
                let reclaimableSize = fileSize / 2

                let appName = url.deletingLastPathComponent().deletingLastPathComponent().deletingPathExtension().lastPathComponent

                let result = JunkScanResult(
                    category: .universalBinary,
                    displayName: "\(appName) - \(url.lastPathComponent)",
                    filePath: url,
                    sizeInBytes: reclaimableSize,
                    lastModified: nil,
                    associatedAppName: appName,
                    safetyLevel: .caution,
                    isSelected: false
                )
                return result
            }
        } catch {
            // lipo 失败，跳过
        }

        return nil
    }
}
