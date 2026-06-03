import Foundation

/// 安全级别
enum SafetyLevel: Comparable, Sendable, CaseIterable {
    /// 安全：缓存、临时文件
    case safe
    /// 谨慎：旧备份、未使用语言
    case caution
    /// 需确认：损坏的偏好设置、启动代理
    case requiresConfirmation
    /// 危险：活跃应用数据
    case dangerous

    var displayName: String {
        switch self {
        case .safe: return "安全"
        case .caution: return "谨慎"
        case .requiresConfirmation: return "需确认"
        case .dangerous: return "危险"
        }
    }
}

/// 安全检查结果
enum SafetyCheckResult: Sendable {
    case safe
    case blocked(reason: String)
    case warning(reason: String)
}

/// 垃圾文件类别
enum JunkCategory: String, CaseIterable, Sendable, Identifiable {
    case cache
    case log
    case temp
    case language
    case universalBinary
    case brokenPreference
    case oldBackup

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .cache: return "archivebox"
        case .log: return "doc.text"
        case .temp: return "trash"
        case .language: return "globe"
        case .universalBinary: return "cpu"
        case .brokenPreference: return "exclamationmark.triangle"
        case .oldBackup: return "externaldrive"
        }
    }

    var displayName: String {
        switch self {
        case .cache: return "缓存文件"
        case .log: return "日志文件"
        case .temp: return "临时文件"
        case .language: return "语言文件"
        case .universalBinary: return "通用二进制"
        case .brokenPreference: return "损坏的偏好设置"
        case .oldBackup: return "旧备份"
        }
    }
}

/// 可扫描项协议
protocol ScanResultItem: Identifiable, Sendable {
    var displayName: String { get }
    var sizeInBytes: UInt64 { get }
    var filePath: URL { get }
    var safetyLevel: SafetyLevel { get }
}

/// 扫描事件
enum ScanEvent<Result: ScanResultItem>: Sendable {
    case started
    case progress(ScanProgress)
    case itemFound(Result)
    case completed([Result])
    case error(ScanError)
}

/// 扫描错误
enum ScanError: Error, Sendable {
    case accessDenied(path: String)
    case fileNotFound(path: String)
    case permissionDenied(path: String)
    case unknownError(Error)

    var localizedDescription: String {
        switch self {
        case .accessDenied(let path): return "访问被拒绝: \(path)"
        case .fileNotFound(let path): return "文件未找到: \(path)"
        case .permissionDenied(let path): return "权限不足: \(path)"
        case .unknownError(let error): return "未知错误: \(error.localizedDescription)"
        }
    }
}
