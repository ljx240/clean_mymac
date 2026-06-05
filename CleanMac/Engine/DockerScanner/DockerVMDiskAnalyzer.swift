import Foundation

/// Docker VM 磁盘分析器
actor DockerVMDiskAnalyzer {
    private let dockerPath = "/usr/local/bin/docker"
    private let homeDirectory = FileManager.default.homeDirectoryForCurrentUser

    // MARK: - VM 磁盘详细分析

    /// 获取 VM 磁盘的详细使用情况
    func getVMDiskBreakdown() async -> VMDiskBreakdown? {
        // 使用 docker system df -v 获取详细信息
        guard let output = await executeDockerCommand(["system", "df", "-v"]) else {
            return nil
        }

        return parseVMBreakdown(output)
    }

    /// 获取所有镜像详情（包括中间层）
    func getDetailedImages() async -> [DetailedImage] {
        guard let output = await executeDockerCommand([
            "images", "-a", "--format", "{{.ID}}\t{{.Repository}}\t{{.Tag}}\t{{.Size}}\t{{.CreatedSince}}\t{{.SharedSize}}\t{{.UniqueSize}}\t{{.VirtualSize}}"
        ]) else {
            return []
        }

        return output.components(separatedBy: .newlines)
            .filter { !$0.isEmpty }
            .compactMap { line -> DetailedImage? in
                let parts = line.components(separatedBy: "\t")
                guard parts.count >= 8 else { return nil }

                return DetailedImage(
                    id: parts[0],
                    repository: parts[1],
                    tag: parts[2],
                    size: parseSize(parts[3]),
                    createdSince: parts[4],
                    sharedSize: parseSize(parts[5]),
                    uniqueSize: parseSize(parts[6]),
                    virtualSize: parseSize(parts[7]),
                    isDangling: parts[1] == "<none>" && parts[2] == "<none>",
                    isIntermediate: parts[1] == "<none>" && parts[2] == "<none>" && parts[3] == "0"
                )
            }
            .sorted { $0.virtualSize > $1.virtualSize }
    }

    /// 获取所有容器详情（包括停止的）
    func getDetailedContainers() async -> [DetailedContainer] {
        guard let output = await executeDockerCommand([
            "ps", "-a", "--format", "{{.ID}}\t{{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Size}}\t{{.CreatedAt}}\t{{.State}}\t{{.RunningFor}}"
        ]) else {
            return []
        }

        return output.components(separatedBy: .newlines)
            .filter { !$0.isEmpty }
            .compactMap { line -> DetailedContainer? in
                let parts = line.components(separatedBy: "\t")
                guard parts.count >= 8 else { return nil }

                let isRunning = parts[6].lowercased() == "running"

                return DetailedContainer(
                    id: parts[0],
                    name: parts[1],
                    image: parts[2],
                    status: parts[3],
                    size: parseContainerSize(parts[4].trimmingCharacters(in: .whitespaces)),
                    createdAt: parts[5],
                    state: parts[6],
                    runningFor: parts[7],
                    isRunning: isRunning
                )
            }
            .sorted { $0.size > $1.size }
    }

    /// 获取所有卷详情
    func getDetailedVolumes() async -> [DetailedVolume] {
        guard let output = await executeDockerCommand([
            "volume", "ls", "--format", "{{.Name}}\t{{.Driver}}\t{{.Mountpoint}}\t{{.Labels}}"
        ]) else {
            return []
        }

        var volumes: [DetailedVolume] = []

        for line in output.components(separatedBy: .newlines).filter({ !$0.isEmpty }) {
            let parts = line.components(separatedBy: "\t")
            guard parts.count >= 3 else { continue }

            // 检查卷是否被使用
            let isUsed = await isVolumeInUse(parts[0])

            volumes.append(DetailedVolume(
                name: parts[0],
                driver: parts[1],
                mountpoint: parts[2],
                labels: parts.count > 3 ? parts[3] : "",
                isUsed: isUsed
            ))
        }

        return volumes
    }

    /// 获取构建缓存详情
    func getDetailedBuildCache() async -> [DetailedBuildCacheEntry] {
        guard let output = await executeDockerCommand([
            "builder", "du", "--format", "{{.ID}}\t{{.Type}}\t{{.Size}}\t{{.CreatedSince}}\t{{.Reclaimable}}\t{{.Description}}"
        ]) else {
            return []
        }

        return output.components(separatedBy: .newlines)
            .filter { !$0.isEmpty }
            .compactMap { line -> DetailedBuildCacheEntry? in
                let parts = line.components(separatedBy: "\t")
                guard parts.count >= 5 else { return nil }

                let isReclaimable = parts[4].lowercased().contains("true") || parts[4].contains("100%")

                return DetailedBuildCacheEntry(
                    id: parts[0],
                    type: parts[1],
                    size: parseSize(parts[2]),
                    createdSince: parts[3],
                    isReclaimable: isReclaimable,
                    description: parts.count > 5 ? parts[5] : ""
                )
            }
            .sorted { $0.size > $1.size }
    }

    // MARK: - 选择性清理

    /// 删除指定镜像
    func removeImage(_ imageID: String, force: Bool = false) async -> Bool {
        var args = ["rmi"]
        if force {
            args.append("-f")
        }
        args.append(imageID)

        return await executeDockerCommand(args) != nil
    }

    /// 批量删除镜像
    func removeImages(_ imageIDs: [String], force: Bool = false) async -> (success: Int, failed: Int) {
        var success = 0
        var failed = 0

        for id in imageIDs {
            if await removeImage(id, force: force) {
                success += 1
            } else {
                failed += 1
            }
        }

        return (success, failed)
    }

    /// 删除指定容器
    func removeContainer(_ containerID: String, force: Bool = false) async -> Bool {
        var args = ["rm"]
        if force {
            args.append("-f")
        }
        args.append(containerID)

        return await executeDockerCommand(args) != nil
    }

    /// 批量删除容器
    func removeContainers(_ containerIDs: [String], force: Bool = false) async -> (success: Int, failed: Int) {
        var success = 0
        var failed = 0

        for id in containerIDs {
            if await removeContainer(id, force: force) {
                success += 1
            } else {
                failed += 1
            }
        }

        return (success, failed)
    }

    /// 删除指定卷
    func removeVolume(_ volumeName: String) async -> Bool {
        return await executeDockerCommand(["volume", "rm", volumeName]) != nil
    }

    /// 批量删除卷
    func removeVolumes(_ volumeNames: [String]) async -> (success: Int, failed: Int) {
        var success = 0
        var failed = 0

        for name in volumeNames {
            if await removeVolume(name) {
                success += 1
            } else {
                failed += 1
            }
        }

        return (success, failed)
    }

    /// 删除指定构建缓存
    func removeBuildCache(_ cacheID: String) async -> Bool {
        return await executeDockerCommand(["builder", "rm", cacheID]) != nil
    }

    /// 批量删除构建缓存
    func removeBuildCache(_ cacheIDs: [String]) async -> (success: Int, failed: Int) {
        var success = 0
        var failed = 0

        for id in cacheIDs {
            if await removeBuildCache(id) {
                success += 1
            } else {
                failed += 1
            }
        }

        return (success, failed)
    }

    // MARK: - 智能清理建议

    /// 获取清理建议
    func getCleanupSuggestions() async -> [CleanupSuggestion] {
        var suggestions: [CleanupSuggestion] = []

        let images = await getDetailedImages()
        let containers = await getDetailedContainers()
        let volumes = await getDetailedVolumes()
        let buildCache = await getDetailedBuildCache()

        // 1. 悬空镜像
        let danglingImages = images.filter { $0.isDangling }
        if !danglingImages.isEmpty {
            let totalSize = danglingImages.reduce(0) { $0 + $1.virtualSize }
            suggestions.append(CleanupSuggestion(
                type: .danglingImages,
                title: "清理悬空镜像",
                description: "发现 \(danglingImages.count) 个悬空镜像（没有标签的镜像）",
                estimatedReclaim: totalSize,
                risk: .low,
                items: danglingImages.map { $0.displayName }
            ))
        }

        // 2. 未使用镜像
        let usedImageIDs = Set(containers.filter { $0.isRunning }.map { $0.image })
        let unusedImages = images.filter { !usedImageIDs.contains($0.id) && !$0.isDangling }
        if !unusedImages.isEmpty {
            let totalSize = unusedImages.reduce(0) { $0 + $1.virtualSize }
            suggestions.append(CleanupSuggestion(
                type: .unusedImages,
                title: "清理未使用镜像",
                description: "发现 \(unusedImages.count) 个未被运行容器使用的镜像",
                estimatedReclaim: totalSize,
                risk: .medium,
                items: unusedImages.map { $0.displayName }
            ))
        }

        // 3. 停止的容器
        let stoppedContainers = containers.filter { !$0.isRunning }
        if !stoppedContainers.isEmpty {
            let totalSize = stoppedContainers.reduce(0) { $0 + $1.size }
            suggestions.append(CleanupSuggestion(
                type: .stoppedContainers,
                title: "清理停止的容器",
                description: "发现 \(stoppedContainers.count) 个已停止的容器",
                estimatedReclaim: totalSize,
                risk: .low,
                items: stoppedContainers.map { $0.name }
            ))
        }

        // 4. 未使用的卷
        let unusedVolumes = volumes.filter { !$0.isUsed }
        if !unusedVolumes.isEmpty {
            suggestions.append(CleanupSuggestion(
                type: .unusedVolumes,
                title: "清理未使用的卷",
                description: "发现 \(unusedVolumes.count) 个未被任何容器使用的卷",
                estimatedReclaim: 0, // 卷大小需要额外计算
                risk: .medium,
                items: unusedVolumes.map { $0.name }
            ))
        }

        // 5. 可回收构建缓存
        let reclaimableCache = buildCache.filter { $0.isReclaimable }
        if !reclaimableCache.isEmpty {
            let totalSize = reclaimableCache.reduce(0) { $0 + $1.size }
            suggestions.append(CleanupSuggestion(
                type: .buildCache,
                title: "清理构建缓存",
                description: "发现 \(reclaimableCache.count) 个可回收的构建缓存",
                estimatedReclaim: totalSize,
                risk: .low,
                items: reclaimableCache.map { "\($0.type) - \($0.createdSince)" }
            ))
        }

        // 6. 大型镜像警告
        let largeImages = images.filter { $0.virtualSize > 1 * 1024 * 1024 * 1024 } // > 1GB
        if !largeImages.isEmpty {
            suggestions.append(CleanupSuggestion(
                type: .largeImages,
                title: "大型镜像",
                description: "发现 \(largeImages.count) 个超过 1GB 的镜像",
                estimatedReclaim: 0,
                risk: .info,
                items: largeImages.map { "\($0.displayName) - \(FileSizeFormatter.string(fromBytes: $0.virtualSize))" }
            ))
        }

        return suggestions.sorted { $0.risk.rawValue < $1.risk.rawValue }
    }

    // MARK: - VM 磁盘压缩

    /// 获取 VM 磁盘压缩建议
    func getVMCompactSuggestion() async -> VMDiskCompactSuggestion? {
        let vmDisk = await getVMDiskPath()
        guard let vmPath = vmDisk.path else { return nil }

        let vmSize = vmDisk.size
        let dockerUsage = await getDockerActualUsage()
        let reclaimable = vmSize > dockerUsage ? vmSize - dockerUsage : 0

        if reclaimable > 5 * 1024 * 1024 * 1024 { // > 5GB
            return VMDiskCompactSuggestion(
                vmPath: vmPath,
                currentSize: vmSize,
                estimatedAfterCompact: dockerUsage,
                reclaimableSpace: reclaimable,
                instructions: [
                    "1. 退出 Docker Desktop",
                    "2. 删除 VM 磁盘文件: rm '\(vmPath)'",
                    "3. 重新打开 Docker Desktop",
                    "Docker 会自动创建新的、更小的 VM 磁盘"
                ]
            )
        }

        return nil
    }

    // MARK: - 私有方法

    private func getVMDiskPath() async -> (path: String?, size: UInt64) {
        let vmPaths = [
            homeDirectory.appendingPathComponent("Library/Containers/com.docker.docker/Data/vms/0/data/Docker.raw"),
            homeDirectory.appendingPathComponent("Library/Containers/com.docker.docker/Data/vms/0/data/Docker.qcow2"),
        ]

        for path in vmPaths {
            if FileManager.default.fileExists(atPath: path.path) {
                if let attrs = try? FileManager.default.attributesOfItem(atPath: path.path),
                   let size = attrs[.size] as? UInt64 {
                    return (path.path, size)
                }
            }
        }

        return (nil, 0)
    }

    private func getDockerActualUsage() async -> UInt64 {
        guard let output = await executeDockerCommand(["system", "df", "--format", "{{.Size}}"]) else {
            return 0
        }

        var total: UInt64 = 0
        for line in output.components(separatedBy: .newlines).filter({ !$0.isEmpty }) {
            total += parseSize(line)
        }

        return total
    }

    private func isVolumeInUse(_ volumeName: String) async -> Bool {
        guard let output = await executeDockerCommand([
            "ps", "-a", "--filter", "volume=\(volumeName)", "--format", "{{.ID}}"
        ]) else {
            return false
        }

        return !output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func parseVMBreakdown(_ output: String) -> VMDiskBreakdown? {
        let lines = output.components(separatedBy: .newlines).filter { !$0.isEmpty }

        var images: [VMBreakdownItem] = []
        var containers: [VMBreakdownItem] = []
        var volumes: [VMBreakdownItem] = []
        var buildCache: [VMBreakdownItem] = []

        var currentSection = ""

        for line in lines {
            if line.contains("Images") {
                currentSection = "images"
                continue
            } else if line.contains("Containers") {
                currentSection = "containers"
                continue
            } else if line.contains("Local Volumes") {
                currentSection = "volumes"
                continue
            } else if line.contains("Build Cache") {
                currentSection = "buildCache"
                continue
            }

            let parts = line.components(separatedBy: "\t").filter { !$0.isEmpty }
            guard parts.count >= 4 else { continue }

            let item = VMBreakdownItem(
                name: parts[0],
                totalCount: Int(parts[1]) ?? 0,
                activeCount: Int(parts[2]) ?? 0,
                size: parseSize(parts[3]),
                reclaimable: parts.count > 4 ? parseSize(parts[4]) : 0
            )

            switch currentSection {
            case "images":
                images.append(item)
            case "containers":
                containers.append(item)
            case "volumes":
                volumes.append(item)
            case "buildCache":
                buildCache.append(item)
            default:
                break
            }
        }

        return VMDiskBreakdown(
            images: images,
            containers: containers,
            volumes: volumes,
            buildCache: buildCache
        )
    }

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
}

// MARK: - 数据模型

struct VMDiskBreakdown {
    let images: [VMBreakdownItem]
    let containers: [VMBreakdownItem]
    let volumes: [VMBreakdownItem]
    let buildCache: [VMBreakdownItem]

    var totalReclaimable: UInt64 {
        images.reduce(0) { $0 + $1.reclaimable } +
        containers.reduce(0) { $0 + $1.reclaimable } +
        volumes.reduce(0) { $0 + $1.reclaimable } +
        buildCache.reduce(0) { $0 + $1.reclaimable }
    }
}

struct VMBreakdownItem: Identifiable {
    let id = UUID()
    let name: String
    let totalCount: Int
    let activeCount: Int
    let size: UInt64
    let reclaimable: UInt64
}

struct DetailedImage: Identifiable {
    let id: String
    let repository: String
    let tag: String
    let size: UInt64
    let createdSince: String
    let sharedSize: UInt64
    let uniqueSize: UInt64
    let virtualSize: UInt64
    let isDangling: Bool
    let isIntermediate: Bool

    var displayName: String {
        if isDangling {
            return "<none>:<none>"
        }
        return "\(repository):\(tag)"
    }
}

struct DetailedContainer: Identifiable {
    let id: String
    let name: String
    let image: String
    let status: String
    let size: UInt64
    let createdAt: String
    let state: String
    let runningFor: String
    let isRunning: Bool
}

struct DetailedVolume: Identifiable {
    var id: String { name }
    let name: String
    let driver: String
    let mountpoint: String
    let labels: String
    let isUsed: Bool
}

struct DetailedBuildCacheEntry: Identifiable {
    let id: String
    let type: String
    let size: UInt64
    let createdSince: String
    let isReclaimable: Bool
    let description: String
}

struct CleanupSuggestion: Identifiable {
    let id = UUID()
    let type: CleanupType
    let title: String
    let description: String
    let estimatedReclaim: UInt64
    let risk: CleanupRisk
    let items: [String]

    enum CleanupType {
        case danglingImages
        case unusedImages
        case stoppedContainers
        case unusedVolumes
        case buildCache
        case largeImages
    }

    enum CleanupRisk: Int, Comparable {
        case low = 0
        case medium = 1
        case high = 2
        case info = 3

        static func < (lhs: CleanupRisk, rhs: CleanupRisk) -> Bool {
            lhs.rawValue < rhs.rawValue
        }

        var color: String {
            switch self {
            case .low: return "green"
            case .medium: return "orange"
            case .high: return "red"
            case .info: return "blue"
            }
        }

        var displayName: String {
            switch self {
            case .low: return "低风险"
            case .medium: return "中风险"
            case .high: return "高风险"
            case .info: return "信息"
            }
        }
    }
}

struct VMDiskCompactSuggestion {
    let vmPath: String
    let currentSize: UInt64
    let estimatedAfterCompact: UInt64
    let reclaimableSpace: UInt64
    let instructions: [String]
}
