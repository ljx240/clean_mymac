import Foundation
import AppKit

/// 安全防护层 - 保护系统关键文件不被删除
struct SafetyGuard: Sendable {

    // MARK: - 永不删除的路径（前缀匹配）

    static let protectedPaths: Set<String> = [
        // 系统目录
        "/System",
        "/usr",
        "/bin",
        "/sbin",
        "/private/etc",
        "/private/var",
        "/opt",
        "/cores",
        "/Library/Apple",
        "/Library/Extensions",
        "/Library/Frameworks",
        "/Library/LaunchDaemons",
        "/Library/PreferencePanes",
        "/Library/Printers",
        "/Library/Java",
        "/Library/Ruby",
        "/Library/Python",

        // 关键用户数据
        NSHomeDirectory() + "/Library/Containers",
        NSHomeDirectory() + "/Library/Group Containers",
        NSHomeDirectory() + "/Library/WebKit",
        NSHomeDirectory() + "/Library/Application Support",
        NSHomeDirectory() + "/Library/Accounts",
        NSHomeDirectory() + "/Library/CloudStorage",
        NSHomeDirectory() + "/Library/Developer",
        NSHomeDirectory() + "/Library/Fonts",
        NSHomeDirectory() + "/Library/Spelling",
        NSHomeDirectory() + "/Library/Keychains",
        NSHomeDirectory() + "/Library/Mail",
        NSHomeDirectory() + "/Library/Safari/History.db",
        NSHomeDirectory() + "/Library/Safari/CloudTabs.db",
        NSHomeDirectory() + "/Library/Calendars",
        NSHomeDirectory() + "/Library/Reminders",
        NSHomeDirectory() + "/Library/Messages",
        NSHomeDirectory() + "/Library/IdentityServices",
        NSHomeDirectory() + "/Library/Saved Application State",

        // 用户目录
        NSHomeDirectory() + "/.Trash",
        NSHomeDirectory() + "/Documents",
        NSHomeDirectory() + "/Desktop",
        NSHomeDirectory() + "/Downloads",
        NSHomeDirectory() + "/Pictures",
        NSHomeDirectory() + "/Music",
        NSHomeDirectory() + "/Movies",
        NSHomeDirectory() + "/Public",

        // Shell 配置
        NSHomeDirectory() + "/.zshrc",
        NSHomeDirectory() + "/.bashrc",
        NSHomeDirectory() + "/.zprofile",
        NSHomeDirectory() + "/.bash_profile",
        NSHomeDirectory() + "/.profile",
        NSHomeDirectory() + "/.ssh",
        NSHomeDirectory() + "/.gnupg",
        NSHomeDirectory() + "/.gitconfig",
        NSHomeDirectory() + "/.npmrc",
        NSHomeDirectory() + "/.cargo",
        NSHomeDirectory() + "/.rustup",
    ]

    // MARK: - 受保护的 Bundle ID 前缀

    static let protectedBundlePrefixes: Set<String> = [
        "com.apple.",
        "com.microsoft.autoupdate",
        "com.google.Keystone",
    ]

    // MARK: - 安全检查

    /// 检查路径是否安全删除
    func isSafeToDelete(_ url: URL) -> SafetyCheckResult {
        let path = url.path

        // 1. 路径黑名单检查
        for protected in Self.protectedPaths {
            if path.hasPrefix(protected) || path == protected {
                return .blocked(reason: "系统保护路径: \(protected)")
            }
        }

        // 2. 检查是否是系统关键文件
        if isSystemCriticalFile(path) {
            return .blocked(reason: "系统关键文件")
        }

        return .safe
    }

    /// 检查扫描项的安全级别
    func classifySafetyLevel(
        _ url: URL,
        category: JunkCategory,
        lastModified: Date? = nil,
        bundleID: String? = nil
    ) -> SafetyLevel {
        // 检查路径是否受保护
        let checkResult = isSafeToDelete(url)
        if case .blocked = checkResult {
            return .dangerous
        }

        // 检查 Bundle ID 是否受保护
        if let bundleID = bundleID {
            for prefix in Self.protectedBundlePrefixes {
                if bundleID.hasPrefix(prefix) {
                    return .dangerous
                }
            }
        }

        // 检查文件是否最近被修改（24小时内）
        if let lastModified = lastModified {
            let hoursSinceModified = Date().timeIntervalSince(lastModified) / 3600
            if hoursSinceModified < 24 {
                return .dangerous
            }
        }

        // 按类别分类
        switch category {
        case .cache, .log, .temp:
            return .safe
        case .language, .oldBackup:
            return .caution
        case .brokenPreference:
            return .requiresConfirmation
        case .universalBinary:
            return .caution
        }
    }

    /// 检查应用是否正在运行
    func isAppRunning(bundleID: String) -> Bool {
        NSWorkspace.shared.runningApplications.contains {
            $0.bundleIdentifier == bundleID
        }
    }

    // MARK: - 私有方法

    private func isSystemCriticalFile(_ path: String) -> Bool {
        let criticalFiles = [
            "/.DS_Store",
            "/.localized",
            ".com.apple.mobilecontainermanager",
        ]
        return criticalFiles.contains { path.hasSuffix($0) }
    }

    // MARK: - 符号链接安全检查

    /// 检查路径是否是符号链接（防止符号链接攻击）
    func isSymbolicLink(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink ?? false
    }

    /// 安全检查：跳过符号链接指向受保护路径的情况
    func isSafeToTraverse(_ url: URL) -> Bool {
        if isSymbolicLink(url) {
            // 符号链接目标不能指向受保护路径
            let resolved = url.resolvingSymlinksInPath()
            if case .safe = isSafeToDelete(resolved) {
                return true
            }
            return false
        }
        return true
    }

    // MARK: - 批量安全检查

    /// 过滤出安全可删除的项目
    func filterSafeItems(_ items: [JunkScanResult]) -> [JunkScanResult] {
        items.filter { item in
            let check = isSafeToDelete(item.filePath)
            if case .blocked = check { return false }
            return true
        }
    }

    // MARK: - 清理前安全验证

    /// 清理前验证：检查是否有危险项
    func validateBeforeClean(_ items: [JunkScanResult]) -> (safe: [JunkScanResult], dangerous: [JunkScanResult]) {
        var safe: [JunkScanResult] = []
        var dangerous: [JunkScanResult] = []

        for item in items {
            if item.safetyLevel == .dangerous || item.safetyLevel == .requiresConfirmation {
                dangerous.append(item)
            } else {
                safe.append(item)
            }
        }

        return (safe, dangerous)
    }
}
