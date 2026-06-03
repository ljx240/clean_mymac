import Foundation

// MARK: - 清理协议

/// 可清理项协议
protocol CleanableItem {
    var path: URL { get }
    var sizeInBytes: UInt64 { get }
    var safetyLevel: SafetyLevel { get }
    var canMoveToTrash: Bool { get }
}

// MARK: - 统一错误处理

/// 应用错误类型
enum CleanMacError: LocalizedError, Sendable {
    case accessDenied(path: String)
    case fileNotFound(path: String)
    case permissionDenied(path: String)
    case appIsRunning(name: String)
    case safetyBlocked(path: String, reason: String)
    case scanFailed(underlying: String)
    case cleanFailed(path: String, reason: String)

    var errorDescription: String? {
        switch self {
        case .accessDenied(let path):
            return "访问被拒绝: \(path)"
        case .fileNotFound(let path):
            return "文件未找到: \(path)"
        case .permissionDenied(let path):
            return "权限不足: \(path)"
        case .appIsRunning(let name):
            return "\(name) 正在运行，请先退出应用"
        case .safetyBlocked(let path, let reason):
            return "安全限制: \(path) - \(reason)"
        case .scanFailed(let underlying):
            return "扫描失败: \(underlying)"
        case .cleanFailed(let path, let reason):
            return "清理失败: \(path) - \(reason)"
        }
    }
}

/// 操作结果
enum OperationResult<T> {
    case success(T)
    case partialSuccess(T, errors: [CleanMacError])
    case failure(CleanMacError)
}
