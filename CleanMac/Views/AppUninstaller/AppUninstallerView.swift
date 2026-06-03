import SwiftUI

/// 应用卸载视图
struct AppUninstallerView: View {
    @State private var viewModel = AppUninstallerViewModel()

    var body: some View {
        VStack(spacing: 0) {
            // 顶部工具栏
            headerSection

            Divider()
                .opacity(0.5)

            // 内容区域
            Group {
                if viewModel.isLoading {
                    loadingView
                } else if viewModel.apps.isEmpty {
                    emptyStateView
                } else {
                    appListView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .sheet(item: $viewModel.selectedApp) { app in
            AppDetailView(app: app, viewModel: viewModel)
        }
        .task {
            await viewModel.loadInstalledApps()
        }
    }

    // MARK: - 标题区
    private var headerSection: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: DS.spaceS) {
                Text("应用卸载")
                    .font(DS.fontTitle)
                    .foregroundStyle(DS.textPrimary)

                Text("完全卸载应用及其关联文件")
                    .font(DS.fontBody)
                    .foregroundStyle(DS.textSecondary)
            }

            Spacer()

            HStack(spacing: DS.spaceM) {
                // 搜索框
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(DS.textTertiary)
                    TextField("搜索应用...", text: $viewModel.searchText)
                        .textFieldStyle(.plain)
                }
                .padding(DS.spaceS)
                .background(DS.bgTertiary)
                .clipShape(RoundedRectangle(cornerRadius: DS.radiusS))

                // 排序选择
                Picker("排序", selection: $viewModel.sortOption) {
                    ForEach(AppSortOption.allCases) { option in
                        Text(option.displayName).tag(option)
                    }
                }
                .pickerStyle(.menu)
                .frame(width: 120)

                // 刷新按钮
                Button(action: {
                    Task { await viewModel.loadInstalledApps() }
                }) {
                    Image(systemName: "arrow.clockwise")
                        .foregroundStyle(DS.textSecondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, DS.spaceXXXL)
        .padding(.vertical, DS.spaceXL)
    }

    // MARK: - 加载中视图
    private var loadingView: some View {
        VStack(spacing: DS.spaceXL) {
            Spacer()

            ProgressView()
                .scaleEffect(1.5)

            Text("正在扫描已安装应用...")
                .font(DS.fontHeadline)
                .foregroundStyle(DS.textSecondary)

            Spacer()
        }
    }

    // MARK: - 空状态
    private var emptyStateView: some View {
        VStack(spacing: DS.spaceXXL) {
            Spacer()

            ZStack {
                Circle()
                    .fill(DS.success.opacity(0.1))
                    .frame(width: 120, height: 120)

                Image(systemName: "app.badge.checkmark")
                    .font(.system(size: 48, weight: .light))
                    .foregroundStyle(DS.success)
            }

            VStack(spacing: DS.spaceM) {
                Text("应用列表为空")
                    .font(DS.fontTitle2)
                    .foregroundStyle(DS.textPrimary)

                Text("未发现可卸载的应用")
                    .font(DS.fontBody)
                    .foregroundStyle(DS.textSecondary)
            }

            Spacer()
        }
    }

    // MARK: - 应用列表
    private var appListView: some View {
        ScrollView {
            LazyVGrid(columns: [
                GridItem(.adaptive(minimum: 160, maximum: 200))
            ], spacing: DS.spaceL) {
                ForEach(viewModel.filteredApps) { app in
                    AppCardView(app: app) {
                        viewModel.selectedApp = app
                    }
                }
            }
            .padding(DS.spaceXL)
        }
    }
}

// MARK: - 应用卡片视图

struct AppCardView: View {
    let app: InstalledApp
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: DS.spaceS) {
                // 应用图标
                AppIconView(appPath: app.installPath)
                    .frame(width: 48, height: 48)

                // 应用名称
                Text(app.displayName)
                    .font(DS.fontCaption)
                    .foregroundStyle(DS.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)

                // 版本和大小
                VStack(spacing: 2) {
                    Text("v\(app.version)")
                        .font(DS.fontCaption3)
                        .foregroundStyle(DS.textSecondary)

                    Text(FileSizeFormatter.string(fromBytes: app.totalSize))
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(DS.textSecondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(DS.spaceM)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: DS.radiusM))
            .hoverEffect()
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 应用图标视图

struct AppIconView: View {
    let appPath: URL
    @State private var iconImage: NSImage?

    var body: some View {
        Group {
            if let icon = iconImage {
                Image(nsImage: icon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else {
                Image(systemName: "app.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(DS.primary)
            }
        }
        .onAppear {
            loadIcon()
        }
    }

    private func loadIcon() {
        // 在后台线程加载图标
        Task.detached(priority: .userInitiated) {
            let icon = NSWorkspace.shared.icon(forFile: appPath.path)
            icon.size = NSSize(width: 48, height: 48)

            await MainActor.run {
                self.iconImage = icon
            }
        }
    }
}
