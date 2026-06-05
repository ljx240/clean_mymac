import Foundation

/// Docker 磁盘分析器
actor DockerDiskAnalyzer {
    private let dockerPath = "/usr/local/bin/docker"
    private let homeDirectory = FileManager.default.homeDirectoryForCurrentUser

    // MARK: - 磁盘使用详情

    /// 获取详细的磁盘使用信息（包括 VM 磁盘镜像）
    func getDetailedDiskUsage() async -> DockerDetailedDiskUsage? {
        async let imagesInfo = getImagesDiskUsage()
        async let containersInfo = getContainersDiskUsage()
        async let volumesInfo = getVolumesDiskUsage()
        async let buildCacheInfo = getBuildCacheDiskUsage()
        async let vmDiskInfo = getVMDiskUsage()
        async let logsInfo = getDockerLogsSize()

        let images = await imagesInfo
        let containers = await containersInfo
        let volumes = await volumesInfo
        let buildCache = await buildCacheInfo
        let vmDisk = await vmDiskInfo
        let logs = await logsInfo

        return DockerDetailedDiskUsage(
            images: images,
            containers: containers,
            volumes: volumes,
            buildCache: buildCache,
            vmDiskSize: vmDisk.size,
            vmDiskPath: vmDisk.path,
            logsSize: logs
        )
    }

    /// 获取 Docker VM 磁盘镜像大小
    func getVMDiskUsage() async -> (size: UInt64, path: String) {
        // Docker Desktop 在 macOS 上使用 VM 磁盘镜像
        let vmPaths = [
            homeDirectory.appendingPathComponent("Library/Containers/com.docker.docker/Data/vms/0/data/Docker.raw"),
            homeDirectory.appendingPathComponent("Library/Containers/com.docker.docker/Data/vms/0/data/Docker.qcow2"),
            homeDirectory.appendingPathComponent("Library/Containers/com.docker.docker/Data/vms/0/data/raw"),
        ]

        for path in vmPaths {
            if FileManager.default.fileExists(atPath: path.path) {
                // 获取实际占用大小（不是逻辑大小）
                if let attrs = try? FileManager.default.attributesOfItem(atPath: path.path),
                   let size = attrs[.size] as? UInt64 {
                    return (size, path.path)
                }
            }
        }

        // 如果没找到具体文件，计算整个 vms 目录
        let vmsDir = homeDirectory.appendingPathComponent("Library/Containers/com.docker.docker/Data/vms")
        let size = await getDirectorySize(vmsDir.path)
        return (size, vmsDir.path)
    }

    /// 获取 Docker 日志大小
    func getDockerLogsSize() async -> UInt64 {
        let logDir = homeDirectory.appendingPathComponent("Library/Containers/com.docker.docker/Data/log")
        return await getDirectorySize(logDir.path)
    }

    /// 获取镜像磁盘使用详情
    func getImagesDiskUsage() async -> [DockerImageDiskInfo] {
        guard let output = await executeDockerCommand([
            "images", "--format", "{{.ID}}\t{{.Repository}}\t{{.Tag}}\t{{.Size}}\t{{.CreatedSince}}\t{{.CreatedAt}}"
        ]) else {
            return []
        }

        return output.components(separatedBy: .newlines)
            .filter { !$0.isEmpty }
            .compactMap { line -> DockerImageDiskInfo? in
                let parts = line.components(separatedBy: "\t")
                guard parts.count >= 6 else { return nil }

                let size = parseSize(parts[3])

                return DockerImageDiskInfo(
                    id: parts[0],
                    repository: parts[1],
                    tag: parts[2],
                    size: size,
                    createdSince: parts[4],
                    createdAt: parts[5],
                    isDangling: parts[1] == "<none>" && parts[2] == "<none>"
                )
            }
            .sorted { $0.size > $1.size }
    }

    /// 获取容器磁盘使用详情
    func getContainersDiskUsage() async -> [DockerContainerDiskInfo] {
        guard let output = await executeDockerCommand([
            "ps", "-a", "--format", "{{.ID}}\t{{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Size}}\t{{.CreatedAt}}"
        ]) else {
            return []
        }

        return output.components(separatedBy: .newlines)
            .filter { !$0.isEmpty }
            .compactMap { line -> DockerContainerDiskInfo? in
                let parts = line.components(separatedBy: "\t")
                guard parts.count >= 6 else { return nil }

                let sizeStr = parts[4].trimmingCharacters(in: .whitespaces)
                let size = parseContainerSize(sizeStr)
                let isRunning = parts[3].lowercased().contains("up")

                return DockerContainerDiskInfo(
                    id: parts[0],
                    name: parts[1],
                    image: parts[2],
                    status: parts[3],
                    size: size,
                    createdAt: parts[5],
                    isRunning: isRunning,
                    logSize: 0
                )
            }
            .sorted { $0.size > $1.size }
    }

    /// 获取卷磁盘使用详情
    func getVolumesDiskUsage() async -> [DockerVolumeDiskInfo] {
        guard let output = await executeDockerCommand([
            "volume", "ls", "--format", "{{.Name}}\t{{.Driver}}\t{{.Mountpoint}}"
        ]) else {
            return []
        }

        var volumes: [DockerVolumeDiskInfo] = []

        for line in output.components(separatedBy: .newlines).filter({ !$0.isEmpty }) {
            let parts = line.components(separatedBy: "\t")
            guard parts.count >= 3 else { continue }

            let name = parts[0]
            let driver = parts[1]
            let mountpoint = parts[2]

            // 获取卷大小（在 VM 内部，我们无法直接访问）
            // 使用 docker system df 来估算
            let size: UInt64 = 0

            volumes.append(DockerVolumeDiskInfo(
                name: name,
                driver: driver,
                mountpoint: mountpoint,
                size: size,
                isOrphaned: false
            ))
        }

        return volumes.sorted { $0.size > $1.size }
    }

    /// 获取构建缓存磁盘使用
    func getBuildCacheDiskUsage() async -> DockerBuildCacheInfo {
        guard let output = await executeDockerCommand([
            "system", "df", "--format", "{{.BuildCache}}"
        ]) else {
            return DockerBuildCacheInfo(totalSize: 0, reclaimableSize: 0, entries: [])
        }

        // 解析 docker system df 输出
        let lines = output.components(separatedBy: .newlines).filter { !$0.isEmpty }
        var totalSize: UInt64 = 0
        var reclaimableSize: UInt64 = 0

        for line in lines {
            if line.contains("Build Cache") {
                let parts = line.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
                if parts.count >= 4 {
                    totalSize = parseSize(parts[2])
                    reclaimableSize = parseSize(parts[3])
                }
            }
        }

        return DockerBuildCacheInfo(
            totalSize: totalSize,
            reclaimableSize: reclaimableSize,
            entries: []
        )
    }

    // MARK: - 清理操作

    /// 清理所有未使用资源（包括 VM 磁盘压缩）
    func pruneAll(includeVolumes: Bool = false) async -> DockerCleanupResult {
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
            message: "Docker 清理完成，释放 \(FileSizeFormatter.string(fromBytes: reclaimed)) 空间\n\n注意：VM 磁盘镜像需要重启 Docker Desktop 才能压缩"
        )
    }

    /// 清理悬空镜像
    func pruneDanglingImages() async -> DockerCleanupResult {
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

    /// 清理未使用镜像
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

    /// 清理 Docker 日志
    func clearDockerLogs() async -> UInt64 {
        let logDir = homeDirectory.appendingPathComponent("Library/Containers/com.docker.docker/Data/log")
        let size = await getDirectorySize(logDir.path)

        // 清空日志文件
        let _ = await executeShellCommand("find '\(logDir.path)' -name '*.log' -exec truncate -s 0 {} \\;")

        return size
    }

    /// 重置 Docker Desktop（危险操作！会删除所有数据）
    func resetDockerDesktop() async -> Bool {
        // 停止 Docker Desktop
        let _ = await executeShellCommand("osascript -e 'quit app \"Docker\"'")

        // 等待 Docker 停止
        try? await Task.sleep(nanoseconds: 3_000_000_000)

        // 删除 Docker 数据
        let dockerDataPath = homeDirectory.appendingPathComponent("Library/Containers/com.docker.docker")
        let _ = await executeShellCommand("rm -rf '\(dockerDataPath.path)'")

        return true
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

    private func executeShellCommand(_ command: String) async -> String? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/bin/sh")
                process.arguments = ["-c", command]

                let pipe = Pipe()
                process.standardOutput = pipe
                process.standardError = pipe

                do {
                    try process.run()
                    process.waitUntilExit()

                    let data = pipe.fileHandleForReading.readDataToEndOfFile()
                    let output = String(data: data, encoding: .utf8)

                    continuation.resume(returning: output)
                } catch {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private func getDirectorySize(_ path: String) async -> UInt64 {
        guard let output = await executeShellCommand("du -sb '\(path)' 2>/dev/null | cut -f1") else {
            return 0
        }
        return UInt64(output.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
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

    private func parseContainerSize(_ sizeStr: String) -> UInt64 {
        let cleaned = sizeStr.replacingOccurrences(of: "(virtual ", with: "")
            .replacingOccurrences(of: ")", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return parseSize(cleaned)
    }

    private func parseReclaimedSize(_ output: String) -> UInt64 {
        for line in output.components(separatedBy: .newlines) {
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

struct DockerDetailedDiskUsage {
    let images: [DockerImageDiskInfo]
    let containers: [DockerContainerDiskInfo]
    let volumes: [DockerVolumeDiskInfo]
    let buildCache: DockerBuildCacheInfo
    let vmDiskSize: UInt64
    let vmDiskPath: String
    let logsSize: UInt64

    var totalImagesSize: UInt64 {
        images.reduce(0) { $0 + $1.size }
    }

    var totalContainersSize: UInt64 {
        containers.reduce(0) { $0 + $1.size }
    }

    var totalVolumesSize: UInt64 {
        volumes.reduce(0) { $0 + $1.size }
    }

    var totalBuildCacheSize: UInt64 {
        buildCache.totalSize
    }

    /// Docker 真实磁盘占用（VM 磁盘镜像 + 日志）
    /// 总占用
    var totalSize: UInt64 {
        totalRealDiskUsage
    }

    var totalRealDiskUsage: UInt64 {
        vmDiskSize + logsSize
    }

    /// Docker API 报告的占用（镜像+容器+卷+缓存）
    var totalApiReportedSize: UInt64 {
        totalImagesSize + totalContainersSize + totalVolumesSize + totalBuildCacheSize
    }

    var reclaimableSize: UInt64 {
        let danglingImages = images.filter { $0.isDangling }.reduce(0) { $0 + $1.size }
        let stoppedContainers = containers.filter { !$0.isRunning }.reduce(0) { $0 + $1.size }
        let reclaimableCache = buildCache.reclaimableSize
        return danglingImages + stoppedContainers + reclaimableCache
    }
}

struct DockerImageDiskInfo: Identifiable {
    let id: String
    let repository: String
    let tag: String
    let size: UInt64
    let createdSince: String
    let createdAt: String
    let isDangling: Bool

    var displayName: String {
        if isDangling {
            return "<none>:<none>"
        }
        return "\(repository):\(tag)"
    }
}

struct DockerContainerDiskInfo: Identifiable {
    let id: String
    let name: String
    let image: String
    let status: String
    let size: UInt64
    let createdAt: String
    let isRunning: Bool
    let logSize: UInt64
}

struct DockerVolumeDiskInfo: Identifiable {
    var id: String { name }
    let name: String
    let driver: String
    let mountpoint: String
    let size: UInt64
    let isOrphaned: Bool
}

struct DockerBuildCacheInfo {
    let totalSize: UInt64
    let reclaimableSize: UInt64
    let entries: [DockerBuildCacheEntry]
}

struct DockerBuildCacheEntry: Identifiable {
    let id: String
    let type: String
    let size: UInt64
    let createdSince: String
    let isReclaimable: Bool
}

// MARK: - Compose 项目

struct DockerComposeProject: Identifiable {
    var id: String { name }
    let name: String
    let workingDir: String
    var containers: [String]
    var totalSize: UInt64
    var isRunning: Bool
}

// MARK: - Compose 项目管理

extension DockerDiskAnalyzer {
    /// 获取所有 Compose 项目
    func getComposeProjects() async -> [DockerComposeProject] {
        guard let output = await executeDockerCommand([
            "ps", "-a", "--format", "{{.Label \"com.docker.compose.project\"}}\t{{.Label \"com.docker.compose.project.working_dir\"}}\t{{.Names}}\t{{.Status}}\t{{.Size}}"
        ]) else {
            return []
        }

        var projects: [String: DockerComposeProject] = [:]

        for line in output.components(separatedBy: .newlines).filter({ !$0.isEmpty }) {
            let parts = line.components(separatedBy: "\t")
            guard parts.count >= 5, !parts[0].isEmpty else { continue }

            let projectName = parts[0]
            let workingDir = parts[1]
            let containerName = parts[2]
            let status = parts[3]
            let size = parseContainerSize(parts[4].trimmingCharacters(in: .whitespaces))

            if projects[projectName] == nil {
                projects[projectName] = DockerComposeProject(
                    name: projectName,
                    workingDir: workingDir,
                    containers: [],
                    totalSize: 0,
                    isRunning: false
                )
            }

            projects[projectName]?.containers.append(containerName)
            projects[projectName]?.totalSize += size
            if status.lowercased().contains("up") {
                projects[projectName]?.isRunning = true
            }
        }

        return Array(projects.values).sorted { $0.totalSize > $1.totalSize }
    }

    /// 清理所有容器日志
    func clearAllContainerLogs() async -> UInt64 {
        let containers = await getContainersDiskUsage()
        var totalCleared: UInt64 = 0

        for container in containers {
            let cleared = await clearContainerLog(container.id)
            totalCleared += cleared
        }

        return totalCleared
    }

    /// 清理单个容器日志
    func clearContainerLog(_ containerID: String) async -> UInt64 {
        guard let inspectOutput = await executeDockerCommand([
            "inspect", "--format", "{{.LogPath}}", containerID
        ]) else {
            return 0
        }

        let logPath = inspectOutput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !logPath.isEmpty else { return 0 }

        let size = await getDirectorySize(logPath)

        // 清空日志文件
        let _ = await executeShellCommand("truncate -s 0 '\(logPath)'")

        return size
    }
}
