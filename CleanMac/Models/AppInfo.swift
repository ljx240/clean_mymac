import Foundation
import AppKit

/// 已安装应用信息
struct InstalledApp: Identifiable, Sendable {
    let id: String  // bundle ID
    let displayName: String
    let version: String
    let installPath: URL
    let appSize: UInt64
    let totalAssociatedSize: UInt64
    let lastUsedDate: Date?
    var associatedFiles: [AssociatedFile]
    var isSelected: Bool

    var totalSize: UInt64 {
        appSize + totalAssociatedSize
    }
}

/// 关联文件类型
enum AssociatedFileType: String, Sendable, CaseIterable {
    case preference
    case cache
    case container
    case savedState
    case launchAgent
    case log
    case support
    case httpStorage
    case cookie
    case groupContainer

    var icon: String {
        switch self {
        case .preference: return "gearshape"
        case .cache: return "archivebox"
        case .container: return "shippingbox"
        case .savedState: return "square.and.arrow.down"
        case .launchAgent: return "play.circle"
        case .log: return "doc.text"
        case .support: return "folder"
        case .httpStorage: return "network"
        case .cookie: return "leaf"
        case .groupContainer: return "person.3"
        }
    }

    var displayName: String {
        switch self {
        case .preference: return "偏好设置"
        case .cache: return "缓存"
        case .container: return "容器"
        case .savedState: return "保存的状态"
        case .launchAgent: return "启动代理"
        case .log: return "日志"
        case .support: return "应用支持"
        case .httpStorage: return "HTTP存储"
        case .cookie: return "Cookie"
        case .groupContainer: return "共享容器"
        }
    }
}

/// 关联文件
struct AssociatedFile: Identifiable, Sendable {
    let id: UUID
    let path: URL
    let sizeInBytes: UInt64
    let fileType: AssociatedFileType
    let safetyLevel: SafetyLevel
    var isSelected: Bool
}
