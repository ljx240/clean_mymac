import Foundation

/// 磁盘空间监控器 - 使用 statfs 获取磁盘信息
struct DiskSpaceMonitor: Sendable {

    /// 获取磁盘空间快照
    func snapshot(for volume: URL = URL(fileURLWithPath: "/")) -> DiskUsage? {
        var stat = statfs()
        guard statfs(volume.path, &stat) == 0 else {
            return nil
        }

        let blockSize = UInt64(stat.f_bsize)
        let totalBytes = blockSize * UInt64(stat.f_blocks)
        let availableBytes = blockSize * UInt64(stat.f_bavail)
        let usedBytes = totalBytes - availableBytes

        // 获取卷名
        let volumeName = (try? volume.resourceValues(forKeys: [.volumeNameKey]))?.volumeName ?? "Macintosh HD"

        return DiskUsage(
            totalBytes: totalBytes,
            availableBytes: availableBytes,
            usedBytes: usedBytes,
            volumeName: volumeName,
            volumeURL: volume
        )
    }

    /// 计算清理前后差异
    func calculateSavings(before: DiskUsage, after: DiskUsage) -> UInt64 {
        guard after.availableBytes > before.availableBytes else { return 0 }
        return after.availableBytes - before.availableBytes
    }
}
