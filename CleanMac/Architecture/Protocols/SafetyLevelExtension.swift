import SwiftUI

// MARK: - SafetyLevel 扩展 - 统一颜色映射

extension SafetyLevel {
    /// 安全级别对应的颜色
    var color: Color {
        switch self {
        case .safe: return .green
        case .caution: return .yellow
        case .requiresConfirmation: return .orange
        case .dangerous: return .red
        }
    }

    /// 安全级别对应的 SF Symbol
    var icon: String {
        switch self {
        case .safe: return "checkmark.circle.fill"
        case .caution: return "exclamationmark.triangle.fill"
        case .requiresConfirmation: return "questionmark.circle.fill"
        case .dangerous: return "xmark.octagon.fill"
        }
    }
}

// MARK: - 文件类型颜色映射

extension DirectoryNode {
    /// 根据文件类型获取颜色
    static func colorForFileType(_ fileTypes: [String: UInt64], depth: Int) -> Color {
        let baseColors: [Color] = [
            .blue, .green, .orange, .purple, .pink, .cyan, .yellow, .red
        ]

        if let dominantType = fileTypes.max(by: { $0.value < $1.value })?.key {
            switch dominantType {
            case "app", "framework", "dylib":
                return .blue
            case "pdf", "doc", "docx", "txt", "md":
                return .green
            case "jpg", "jpeg", "png", "gif", "heic", "webp":
                return .orange
            case "mp4", "mov", "avi", "mkv":
                return .purple
            case "mp3", "wav", "aac", "flac":
                return .cyan
            default:
                break
            }
        }

        return baseColors[depth % baseColors.count]
    }
}
