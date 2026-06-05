import Foundation

/// Docker 清理引擎
actor DockerScannerEngine {
    private let dockerPath = "/usr/local/bin/docker"

    /// 检查 Docker 是否安装
    func isDockerInstalled() -> Bool {
        FileManager.default.fileExists(atPath: dockerPath)
    }

    /// 检查 Docker 是否运行
    func isDockerRunning() async -> Bool {
        let result = await executeDockerCommand(["info"], timeout: 5)
        return result != nil
    }

    /// 获取 Docker 磁盘使用情况
    func getDiskUsage() async -> DockerDiskUsage? {
        guard let output = await executeDockerCommand(["system", "df", "--format", "json"]) else {
            return nil
        }

        return parseDiskUsage(output)
    }

    /// 获取所有镜像
    func getImages() async -> [DockerImage] {
        guard let output = await executeDockerCommand([
            "images", "--format", "{{.ID}}\t{{.Repository}}\t{{.Tag}}\t{{.Size}}\t{{.CreatedSince}}"
        ]) else {
            return []
        }

        return parseImages(output)
    }

    /// 获取所有容器
    func getContainers(includeStopped: Bool = true) async -> [DockerContainer] {
        var args = ["ps", "--format", "{{.ID}}\t{{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Size}}"]
        if includeStopped {
            args.insert("-a", at: 1)
        }

        guard let output = await executeDockerCommand(args) else {
            return []
        }

        return parseContainers(output)
    }

    /// 获取所有卷
    func getVolumes() async -> [DockerVolume] {
        guard let output = await executeDockerCommand([
            "volume", "ls", "--format", "{{.Name}}\t{{.Driver}}\t{{.Mountpoint}}"
        ]) else {
            return []
        }

        return parseVolumes(output)
    }

    /// 获取构建缓存大小
    func getBuildCacheSize() async -> UInt64 {
        guard let output = await executeDockerCommand([
            "system", "df", "--format", "{{.BuildCache}}"
        ]) else {
            return 0
        }

        return parseSize(output.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    // MARK: - 清理操作

    /// 清理悬空镜像（dangling images）
    func pruneImages() async -> DockerCleanupResult {
        guard let output = await executeDockerCommand(["image", "prune", "-f"]) else {
            return DockerCleanupResult(success: false, reclaimedBytes: 0, message: "执行失败")
        }

        let reclaimed = parseReclaimedSize(output)
        return DockerCleanupResult(
            success: true,
            reclaimedBytes: reclaimed,
            message: "已清理悬空镜像，释放 \(FileSizeFormatter.string(fromBytes: reclaimed)) 空间"
        )
    }

    /// 清理未使用的镜像
    func pruneUnusedImages() async -> DockerCleanupResult {
        guard let output = await executeDockerCommand(["image", "prune", "-a", "-f"]) else {
            return DockerCleanupResult(success: false, reclaimedBytes: 0, message: "执行失败")
        }

        let reclaimed = parseReclaimedSize(output)
        return DockerCleanupResult(
            success: true,
            reclaimedBytes: reclaimed,
            message: "已清理未使用镜像，释放 \(FileSizeFormatter.string(fromBytes: reclaimed)) 空间"
        )
    }

    /// 清理停止的容器
    func pruneContainers() async -> DockerCleanupResult {
        guard let output = await executeDockerCommand(["container", "prune", "-f"]) else {
            return DockerCleanupResult(success: false, reclaimedBytes: 0, message: "执行失败")
        }

        let reclaimed = parseReclaimedSize(output)
        return DockerCleanupResult(
            success: true,
            reclaimedBytes: reclaimed,
            message: "已清理停止的容器，释放 \(FileSizeFormatter.string(fromBytes: reclaimed)) 空间"
        )
    }

    /// 清理未使用的卷
    func pruneVolumes() async -> DockerCleanupResult {
        guard let output = await executeDockerCommand(["volume", "prune", "-f"]) else {
            return DockerCleanupResult(success: false, reclaimedBytes: 0, message: "执行失败")
        }

        let reclaimed = parseReclaimedSize(output)
        return DockerCleanupResult(
            success: true,
            reclaimedBytes: reclaimed,
            message: "已清理未使用的卷，释放 \(FileSizeFormatter.string(fromBytes: reclaimed)) 空间"
        )
    }

    /// 清理构建缓存
    func pruneBuildCache() async -> DockerCleanupResult {
        guard let output = await executeDockerCommand(["builder", "prune", "-f"]) else {
            return DockerCleanupResult(success: false, reclaimedBytes: 0, message: "执行失败")
        }

        let reclaimed = parseReclaimedSize(output)
        return DockerCleanupResult(
            success: true,
            reclaimedBytes: reclaimed,
            message: "已清理构建缓存，释放 \(FileSizeFormatter.string(fromBytes: reclaimed)) 空间"
        )
    }

    /// 全面清理（系统 prune）
    func systemPrune(includeVolumes: Bool = false) async -> DockerCleanupResult {
        var args = ["system", "prune", "-f"]
        if includeVolumes {
            args.append("--volumes")
        }

        guard let output = await executeDockerCommand(args) else {
            return DockerCleanupResult(success: false, reclaimedBytes: 0, message: "执行失败")
        }

        let reclaimed = parseReclaimedSize(output)
        return DockerCleanupResult(
            success: true,
            reclaimedBytes: reclaimed,
            message: "Docker 全面清理完成，释放 \(FileSizeFormatter.string(fromBytes: reclaimed)) 空间"
        )
    }

    /// 删除指定镜像
    func removeImage(_ imageID: String, force: Bool = false) async -> Bool {
        var args = ["rmi"]
        if force {
            args.append("-f")
        }
        args.append(imageID)

        let result = await executeDockerCommand(args)
        return result != nil
    }

    /// 删除指定容器
    func removeContainer(_ containerID: String, force: Bool = false) async -> Bool {
        var args = ["rm"]
        if force {
            args.append("-f")
        }
        args.append(containerID)

        let result = await executeDockerCommand(args)
        return result != nil
    }

    /// 删除指定卷
    func removeVolume(_ volumeName: String) async -> Bool {
        let result = await executeDockerCommand(["volume", "rm", volumeName])
        return result != nil
    }

    // MARK: - 私有方法

    private func executeDockerCommand(_ args: [String], timeout: TimeInterval = 30) async -> String? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: self.dockerPath)
                process.arguments = args

                let pipe = Pipe()
                process.standardOutput = pipe
                process.standardError = pipe

                do {
                    try process.run()

                    // 设置超时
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

                    if process.terminationStatus == 0 {
                        continuation.resume(returning: output)
                    } else {
                        continuation.resume(returning: nil)
                    }
                } catch {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private func parseDiskUsage(_ output: String) -> DockerDiskUsage? {
        // 解析 docker system df 输出
        let lines = output.components(separatedBy: .newlines).filter { !$0.isEmpty }

        var imagesSize: UInt64 = 0
        var containersSize: UInt64 = 0
        var volumesSize: UInt64 = 0
        var buildCacheSize: UInt64 = 0

        for line in lines {
            if line.contains("Images") {
                imagesSize = parseSizeFromLine(line)
            } else if line.contains("Containers") {
                containersSize = parseSizeFromLine(line)
            } else if line.contains("Local Volumes") {
                volumesSize = parseSizeFromLine(line)
            } else if line.contains("Build Cache") {
                buildCacheSize = parseSizeFromLine(line)
            }
        }

        return DockerDiskUsage(
            imagesSize: imagesSize,
            containersSize: containersSize,
            volumesSize: volumesSize,
            buildCacheSize: buildCacheSize
        )
    }

    private func parseImages(_ output: String) -> [DockerImage] {
        let lines = output.components(separatedBy: .newlines).filter { !$0.isEmpty }

        return lines.compactMap { line in
            let parts = line.components(separatedBy: "\t")
            guard parts.count >= 5 else { return nil }

            return DockerImage(
                id: parts[0],
                repository: parts[1],
                tag: parts[2],
                size: parseSize(parts[3]),
                createdSince: parts[4]
            )
        }
    }

    private func parseContainers(_ output: String) -> [DockerContainer] {
        let lines = output.components(separatedBy: .newlines).filter { !$0.isEmpty }

        return lines.compactMap { line in
            let parts = line.components(separatedBy: "\t")
            guard parts.count >= 5 else { return nil }

            let isRunning = parts[3].lowercased().contains("up")

            return DockerContainer(
                id: parts[0],
                name: parts[1],
                image: parts[2],
                status: parts[3],
                size: parseSize(parts[4]),
                isRunning: isRunning
            )
        }
    }

    private func parseVolumes(_ output: String) -> [DockerVolume] {
        let lines = output.components(separatedBy: .newlines).filter { !$0.isEmpty }

        return lines.compactMap { line in
            let parts = line.components(separatedBy: "\t")
            guard parts.count >= 3 else { return nil }

            return DockerVolume(
                name: parts[0],
                driver: parts[1],
                mountpoint: parts[2]
            )
        }
    }

    private func parseSize(_ sizeStr: String) -> UInt64 {
        let cleaned = sizeStr.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        if cleaned.hasSuffix("gb") {
            if let value = Double(cleaned.replacingOccurrences(of: "gb", with: "")) {
                return UInt64(value * 1024 * 1024 * 1024)
            }
        } else if cleaned.hasSuffix("mb") {
            if let value = Double(cleaned.replacingOccurrences(of: "mb", with: "")) {
                return UInt64(value * 1024 * 1024)
            }
        } else if cleaned.hasSuffix("kb") {
            if let value = Double(cleaned.replacingOccurrences(of: "kb", with: "")) {
                return UInt64(value * 1024)
            }
        } else if cleaned.hasSuffix("b") {
            if let value = Double(cleaned.replacingOccurrences(of: "b", with: "")) {
                return UInt64(value)
            }
        }

        return 0
    }

    private func parseSizeFromLine(_ line: String) -> UInt64 {
        let parts = line.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
        // 查找包含大小信息的部分
        for part in parts {
            if part.lowercased().contains("gb") || part.lowercased().contains("mb") || part.lowercased().contains("kb") {
                return parseSize(part)
            }
        }
        return 0
    }

    private func parseReclaimedSize(_ output: String) -> UInt64 {
        // 解析 "Total reclaimed space: 1.234GB" 格式
        let lines = output.components(separatedBy: .newlines)
        for line in lines {
            if line.contains("Total reclaimed space") || line.contains("reclaimed") {
                let parts = line.components(separatedBy: ":")
                if parts.count >= 2 {
                    return parseSize(parts[1])
                }
            }
        }
        return 0
    }
}

// MARK: - 数据模型

struct DockerDiskUsage {
    let imagesSize: UInt64
    let containersSize: UInt64
    let volumesSize: UInt64
    let buildCacheSize: UInt64

    var totalSize: UInt64 {
        imagesSize + containersSize + volumesSize + buildCacheSize
    }
}

struct DockerImage: Identifiable {
    let id: String
    let repository: String
    let tag: String
    let size: UInt64
    let createdSince: String

    var displayName: String {
        if repository == "<none>" {
            return "<none>:<none>"
        }
        return "\(repository):\(tag)"
    }
}

struct DockerContainer: Identifiable {
    let id: String
    let name: String
    let image: String
    let status: String
    let size: UInt64
    let isRunning: Bool
}

struct DockerVolume: Identifiable {
    var id: String { name }
    let name: String
    let driver: String
    let mountpoint: String
}

struct DockerCleanupResult {
    let success: Bool
    let reclaimedBytes: UInt64
    let message: String
}
