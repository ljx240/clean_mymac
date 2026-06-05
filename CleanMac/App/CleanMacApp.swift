import SwiftUI

/// CleanMac 应用入口
///
/// 一款面向 Apple Silicon 的 Mac 清理工具，
/// 提供系统垃圾清理、应用卸载、重复文件查找和磁盘可视化功能。
@main
struct CleanMacApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(appState)
                .frame(minWidth: 900, minHeight: 600)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1100, height: 700)

        #if os(macOS)
        Settings {
            SettingsView()
        }
        #endif
    }
}

/// 设置窗口
struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettingsView()
                .tabItem {
                    Label("通用", systemImage: "gear")
                }
        }
        .frame(width: 450, height: 250)
    }
}

/// 通用设置页面
struct GeneralSettingsView: View {
    var body: some View {
        Form {
            Section("关于") {
                HStack(spacing: 16) {
                    Image("AboutIcon")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 64, height: 64)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("CleanMac")
                            .font(.title2)
                            .fontWeight(.bold)
                        Text("版本 1.0.0")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text("Apple Silicon 专属清理工具")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.vertical, 8)
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

/// 应用全局状态
@Observable
final class AppState {
    var selectedTab: AppTab = .dashboard
    var diskUsage: DiskUsage?
    let diskMonitor = DiskSpaceMonitor()

    func refreshDiskUsage() {
        diskUsage = diskMonitor.snapshot()
    }
}

/// 应用标签页
enum AppTab: String, CaseIterable, Identifiable {
    case dashboard
    case junkCleaner
    case appUninstaller
    case duplicateFinder
    case diskVisualizer
    case dockerCleaner

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .dashboard: return "square.grid.2x2"
        case .junkCleaner: return "trash"
        case .appUninstaller: return "app.badge.minus"
        case .duplicateFinder: return "doc.on.doc"
        case .diskVisualizer: return "chart.pie"
        case .dockerCleaner: return "shippingbox"
        }
    }

    var displayName: String {
        switch self {
        case .dashboard: return "仪表盘"
        case .junkCleaner: return "系统清理"
        case .appUninstaller: return "应用卸载"
        case .duplicateFinder: return "重复查找"
        case .diskVisualizer: return "磁盘分析"
        case .dockerCleaner: return "Docker"
        }
    }
}
