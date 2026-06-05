import SwiftUI

/// 主内容视图 - 使用 NavigationSplitView 实现侧边栏导航
struct ContentView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState

        NavigationSplitView {
            SidebarView(selection: $state.selectedTab)
        } detail: {
            detailView(for: appState.selectedTab)
        }
        .navigationSplitViewStyle(.balanced)
        .onAppear {
            appState.refreshDiskUsage()
        }
        .keyboardShortcut("1", modifiers: .command)  // Cmd+1 切换到仪表盘
    }

    @ViewBuilder
    private func detailView(for tab: AppTab) -> some View {
        switch tab {
        case .dashboard:
            DashboardView()
        case .junkCleaner:
            JunkCleanerView()
        case .appUninstaller:
            AppUninstallerView()
        case .duplicateFinder:
            DuplicateFinderView()
        case .diskVisualizer:
            DiskVisualizerView()
        case .dockerCleaner:
            DockerCleanerView()
        }
    }
}
