import Foundation
import AppKit

extension URL {
    /// 是否是目录
    var isDirectory: Bool {
        (try? resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
    }

    /// 文件大小（字节）
    var fileSize: UInt64 {
        UInt64((try? resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
    }

    /// 文件修改日期
    var modificationDate: Date? {
        (try? resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
    }

    /// 文件创建日期
    var creationDate: Date? {
        (try? resourceValues(forKeys: [.creationDateKey]))?.creationDate
    }

    /// 显示名称
    var displayName: String {
        (try? resourceValues(forKeys: [.localizedNameKey]))?.localizedName ?? lastPathComponent
    }

    /// 是否是符号链接
    var isSymbolicLink: Bool {
        (try? resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink ?? false
    }

    /// 获取应用图标（如果是 .app）
    var appIcon: NSImage? {
        guard pathExtension == "app" else { return nil }
        return NSWorkspace.shared.icon(forFile: path)
    }
}
