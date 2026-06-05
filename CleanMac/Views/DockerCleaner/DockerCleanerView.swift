import SwiftUI

/// Docker 清理视图 - 专业美术级 UI
struct DockerCleanerView: View {
    @State private var viewModel = DockerCleanerViewModel()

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
                } else if !viewModel.isDockerInstalled {
                    notInstalledView
                } else if !viewModel.isDockerRunning {
                    notRunningView
                } else {
                    mainContentView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .task {
            await viewModel.loadDockerInfo()
        }
        .alert(isPresented: $viewModel.showAlert) {
            Alert(
                title: Text("操作完成"),
                message: Text(viewModel.cleanupResult?.message ?? viewModel.alertMessage ?? ""),
                dismissButton: .default(Text("确定"))
            )
        }
    }

    // MARK: - 标题区
    private var headerSection: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: DS.spaceS) {
                HStack(spacing: DS.spaceS) {
                    // Docker 图标
                    ZStack {
                        RoundedRectangle(cornerRadius: DS.radiusS)
                            .fill(DS.info.opacity(0.15))
                            .frame(width: 32, height: 32)

                        Image(systemName: "shippingbox.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(DS.info)
                    }

                    Text("Docker 清理")
                        .font(DS.fontTitle)
                        .foregroundStyle(DS.textPrimary)
                }

                Text("清理镜像、容器、卷和构建缓存")
                    .font(DS.fontBody)
                    .foregroundStyle(DS.textSecondary)
            }

            Spacer()

            // 刷新按钮
            Button(action: {
                Task { await viewModel.loadDockerInfo() }
            }) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(DS.textSecondary)
                    .frame(width: 36, height: 36)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .hoverEffect()
        }
        .padding(.horizontal, DS.spaceXXXL)
        .padding(.vertical, DS.spaceXL)
    }

    // MARK: - 加载中
    private var loadingView: some View {
        VStack(spacing: DS.spaceXXL) {
            Spacer()

            ZStack {
                Circle()
                    .stroke(DS.bgTertiary, lineWidth: 6)
                    .frame(width: 60, height: 60)

                Circle()
                    .trim(from: 0, to: 0.7)
                    .stroke(DS.gradientPrimary, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .frame(width: 60, height: 60)
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1).repeatForever(autoreverses: false), value: UUID())

                Image(systemName: "shippingbox.fill")
                    .font(.system(size: 24, weight: .light))
                    .foregroundStyle(DS.primary)
            }

            VStack(spacing: DS.spaceS) {
                Text("正在加载 Docker 信息...")
                    .font(DS.fontHeadline)
                    .foregroundStyle(DS.textPrimary)

                Text("请稍候")
                    .font(DS.fontCaption)
                    .foregroundStyle(DS.textSecondary)
            }

            Spacer()
        }
    }

    // MARK: - 未安装
    private var notInstalledView: some View {
        VStack(spacing: DS.spaceXXXL) {
            Spacer()

            // 图标
            ZStack {
                Circle()
                    .fill(DS.info.opacity(0.08))
                    .frame(width: 140, height: 140)

                Circle()
                    .fill(DS.info.opacity(0.04))
                    .frame(width: 180, height: 180)

                Image(systemName: "shippingbox")
                    .font(.system(size: 56, weight: .ultraLight))
                    .foregroundStyle(DS.info)
            }

            VStack(spacing: DS.spaceL) {
                Text("Docker 未安装")
                    .font(DS.fontTitle2)
                    .foregroundStyle(DS.textPrimary)

                Text("CleanMac 需要 Docker Desktop 才能管理容器资源")
                    .font(DS.fontBody)
                    .foregroundStyle(DS.textSecondary)
                    .multilineTextAlignment(.center)

                Button(action: {
                    if let url = URL(string: "https://www.docker.com/products/docker-desktop/") {
                        NSWorkspace.shared.open(url)
                    }
                }) {
                    HStack(spacing: DS.spaceS) {
                        Image(systemName: "arrow.down.circle.fill")
                        Text("下载 Docker Desktop")
                    }
                    .font(DS.fontCallout)
                    .foregroundStyle(.white)
                    .padding(.horizontal, DS.spaceXXL)
                    .padding(.vertical, DS.spaceM)
                    .background(DS.gradientCool)
                    .clipShape(RoundedRectangle(cornerRadius: DS.radiusM))
                    .shadow(color: DS.info.opacity(0.3), radius: 8, x: 0, y: 4)
                }
                .buttonStyle(.plain)
                .hoverEffect()
            }

            Spacer()
        }
    }

    // MARK: - 未运行
    private var notRunningView: some View {
        VStack(spacing: DS.spaceXXXL) {
            Spacer()

            // 图标
            ZStack {
                Circle()
                    .fill(DS.warning.opacity(0.08))
                    .frame(width: 140, height: 140)

                Circle()
                    .fill(DS.warning.opacity(0.04))
                    .frame(width: 180, height: 180)

                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 56, weight: .ultraLight))
                    .foregroundStyle(DS.warning)
            }

            VStack(spacing: DS.spaceL) {
                Text("Docker 未运行")
                    .font(DS.fontTitle2)
                    .foregroundStyle(DS.textPrimary)

                Text("请启动 Docker Desktop 应用以继续使用")
                    .font(DS.fontBody)
                    .foregroundStyle(DS.textSecondary)
                    .multilineTextAlignment(.center)

                Button(action: {
                    let appURL = URL(fileURLWithPath: "/Applications/Docker.app")
                    NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration())
                }) {
                    HStack(spacing: DS.spaceS) {
                        Image(systemName: "play.fill")
                        Text("启动 Docker Desktop")
                    }
                    .font(DS.fontCallout)
                    .foregroundStyle(.white)
                    .padding(.horizontal, DS.spaceXXL)
                    .padding(.vertical, DS.spaceM)
                    .background(DS.gradientWarm)
                    .clipShape(RoundedRectangle(cornerRadius: DS.radiusM))
                    .shadow(color: DS.warning.opacity(0.3), radius: 8, x: 0, y: 4)
                }
                .buttonStyle(.plain)
                .hoverEffect()
            }

            Spacer()
        }
    }

    // MARK: - 主内容
    private var mainContentView: some View {
        VStack(spacing: 0) {
            // 标签页选择器
            DockerTabBar(selectedTab: $viewModel.selectedTab)

            Divider()
                .opacity(0.5)

            // 标签页内容
            TabView(selection: $viewModel.selectedTab) {
                DockerOverviewTab(viewModel: viewModel)
                    .tag(DockerTab.overview)

                DockerImagesTab(viewModel: viewModel)
                    .tag(DockerTab.images)

                DockerContainersTab(viewModel: viewModel)
                    .tag(DockerTab.containers)

                DockerVolumesTab(viewModel: viewModel)
                    .tag(DockerTab.volumes)

                DockerSuggestionsTab(viewModel: viewModel)
                    .tag(DockerTab.suggestions)
            }
            .tabViewStyle(.automatic)
        }
    }
}

// MARK: - Docker 标签页栏

struct DockerTabBar: View {
    @Binding var selectedTab: DockerTab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(DockerTab.allCases) { tab in
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedTab = tab
                    }
                }) {
                    HStack(spacing: DS.spaceXS) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 14, weight: .medium))
                        Text(tab.displayName)
                            .font(DS.fontCaption)
                    }
                    .foregroundStyle(selectedTab == tab ? DS.primary : DS.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, DS.spaceM)
                    .background(
                        VStack(spacing: 0) {
                            Spacer()
                            if selectedTab == tab {
                                Rectangle()
                                    .fill(DS.primary)
                                    .frame(height: 2)
                            }
                        }
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .background(DS.bgSecondary)
    }
}

// MARK: - 概览标签页

struct DockerOverviewTab: View {
    let viewModel: DockerCleanerViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: DS.spaceXXL) {
                // 磁盘使用概览
                diskUsageOverview

                // 快速清理
                quickCleanSection

                // 可回收资源
                reclaimableSection
            }
            .padding(DS.spaceXL)
        }
    }

    // MARK: - 磁盘使用概览
    private var diskUsageOverview: some View {
        VStack(alignment: .leading, spacing: DS.spaceL) {
            // 标题
            HStack {
                Image(systemName: "chart.pie.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(DS.primary)

                Text("磁盘使用概览")
                    .font(DS.fontHeadline)
                    .foregroundStyle(DS.textPrimary)

                Spacer()
            }

            // VM 磁盘镜像警告（如果很大）
            if let diskUsage = viewModel.diskUsage, diskUsage.vmDiskSize > 10 * 1024 * 1024 * 1024 {
                HStack(spacing: DS.spaceM) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(DS.warning)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("VM 磁盘镜像占用较大")
                            .font(DS.fontCallout)
                            .foregroundStyle(DS.textPrimary)
                        Text("Docker.raw 文件占用 \(FileSizeFormatter.string(fromBytes: diskUsage.vmDiskSize))，需要重启 Docker Desktop 才能压缩")
                            .font(DS.fontCaption)
                            .foregroundStyle(DS.textSecondary)
                    }

                    Spacer()

                    Button("重启 Docker") {
                        Task {
                            let _ = await NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications/Docker.app"))
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                .padding(DS.spaceM)
                .background(DS.warning.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: DS.radiusM))
            }

            // 总占用卡片
            HStack(spacing: DS.spaceXXL) {
                // 真实磁盘占用
                VStack(alignment: .leading, spacing: DS.spaceXS) {
                    Text("实际磁盘占用")
                        .font(DS.fontCaption2)
                        .foregroundStyle(DS.textSecondary)

                    Text(FileSizeFormatter.string(fromBytes: viewModel.diskUsage?.totalRealDiskUsage ?? 0))
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.textPrimary)

                    Text("VM 磁盘 + 日志")
                        .font(DS.fontCaption3)
                        .foregroundStyle(DS.textTertiary)
                }

                Spacer()

                // 分隔线
                Rectangle()
                    .fill(DS.bgTertiary)
                    .frame(width: 1, height: 50)

                // 可回收
                VStack(alignment: .trailing, spacing: DS.spaceXS) {
                    Text("可回收空间")
                        .font(DS.fontCaption2)
                        .foregroundStyle(DS.textSecondary)

                    Text(FileSizeFormatter.string(fromBytes: viewModel.reclaimableSize))
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(viewModel.reclaimableSize > 0 ? DS.warning : DS.success)
                }
            }
            .padding(DS.spaceXL)
            .background(DS.bgSecondary)
            .clipShape(RoundedRectangle(cornerRadius: DS.radiusL))

            // 分类详情
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: DS.spaceL) {
                DiskCategoryCard(
                    icon: "internaldrive",
                    label: "VM 磁盘",
                    size: viewModel.diskUsage?.vmDiskSize ?? 0,
                    count: nil,
                    color: DS.danger
                )

                DiskCategoryCard(
                    icon: "opticaldisc",
                    label: "镜像",
                    size: viewModel.diskUsage?.totalImagesSize ?? 0,
                    count: viewModel.diskUsage?.images.count ?? 0,
                    color: DS.primary
                )

                DiskCategoryCard(
                    icon: "shippingbox",
                    label: "容器",
                    size: viewModel.diskUsage?.totalContainersSize ?? 0,
                    count: viewModel.diskUsage?.containers.count ?? 0,
                    color: DS.success
                )
            }

            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: DS.spaceL) {
                DiskCategoryCard(
                    icon: "externaldrive",
                    label: "卷",
                    size: viewModel.diskUsage?.totalVolumesSize ?? 0,
                    count: viewModel.diskUsage?.volumes.count ?? 0,
                    color: DS.warning
                )

                DiskCategoryCard(
                    icon: "hammer",
                    label: "构建缓存",
                    size: viewModel.diskUsage?.totalBuildCacheSize ?? 0,
                    count: viewModel.diskUsage?.buildCache.entries.count ?? 0,
                    color: DS.info
                )

                DiskCategoryCard(
                    icon: "doc.text",
                    label: "日志",
                    size: viewModel.diskUsage?.logsSize ?? 0,
                    count: nil,
                    color: DS.textSecondary
                )
            }
        }
        .modernCard(padding: DS.spaceXL)
    }

    // MARK: - 快速清理
    private var quickCleanSection: some View {
        VStack(alignment: .leading, spacing: DS.spaceL) {
            HStack {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(DS.warning)

                Text("快速清理")
                    .font(DS.fontHeadline)
                    .foregroundStyle(DS.textPrimary)

                Spacer()
            }

            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: DS.spaceL) {
                QuickCleanCard(
                    icon: "opticaldisc",
                    title: "悬空镜像",
                    subtitle: "\(viewModel.danglingImagesCount) 个",
                    color: DS.primary,
                    action: { Task { await viewModel.pruneDanglingImages() } }
                )

                QuickCleanCard(
                    icon: "stop.circle",
                    title: "停止的容器",
                    subtitle: "\(viewModel.stoppedContainersCount) 个",
                    color: DS.success,
                    action: { Task { await viewModel.pruneContainers() } }
                )

                QuickCleanCard(
                    icon: "hammer",
                    title: "构建缓存",
                    subtitle: FileSizeFormatter.string(fromBytes: viewModel.diskUsage?.buildCache.reclaimableSize ?? 0),
                    color: DS.info,
                    action: { Task { await viewModel.pruneBuildCache() } }
                )
            }

            // 全面清理按钮
            Button(action: {
                Task { await viewModel.systemPrune(includeVolumes: false) }
            }) {
                HStack(spacing: DS.spaceS) {
                    Image(systemName: "trash.fill")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Docker 全面清理")
                        .font(DS.fontCallout)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(DS.spaceM)
                .background(DS.gradientDanger)
                .clipShape(RoundedRectangle(cornerRadius: DS.radiusM))
                .shadow(color: DS.danger.opacity(0.3), radius: 8, x: 0, y: 4)
            }
            .buttonStyle(.plain)
            .hoverEffect()
        }
        .modernCard(padding: DS.spaceXL)
    }

    // MARK: - 可回收资源
    private var reclaimableSection: some View {
        VStack(alignment: .leading, spacing: DS.spaceL) {
            HStack {
                Image(systemName: "arrow.3.trianglepath")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(DS.success)

                Text("可回收资源")
                    .font(DS.fontHeadline)
                    .foregroundStyle(DS.textPrimary)

                Spacer()
            }

            VStack(spacing: DS.spaceM) {
                // 悬空镜像
                if viewModel.danglingImagesCount > 0 {
                    ReclaimableRow(
                        icon: "opticaldisc",
                        title: "悬空镜像",
                        description: "没有标签的镜像，通常是构建残留",
                        count: viewModel.danglingImagesCount,
                        action: { Task { await viewModel.pruneDanglingImages() } }
                    )
                }

                // 停止的容器
                if viewModel.stoppedContainersCount > 0 {
                    ReclaimableRow(
                        icon: "shippingbox",
                        title: "停止的容器",
                        description: "已停止的容器可以安全删除",
                        count: viewModel.stoppedContainersCount,
                        action: { Task { await viewModel.pruneContainers() } }
                    )
                }

                // 未使用卷
                if viewModel.unusedVolumesCount > 0 {
                    ReclaimableRow(
                        icon: "externaldrive",
                        title: "未使用的卷",
                        description: "没有被任何容器使用的卷",
                        count: viewModel.unusedVolumesCount,
                        action: { Task { await viewModel.pruneVolumes() } }
                    )
                }

                // 空状态
                if viewModel.danglingImagesCount == 0 && viewModel.stoppedContainersCount == 0 && viewModel.unusedVolumesCount == 0 {
                    HStack(spacing: DS.spaceM) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(DS.success)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("系统很干净")
                                .font(DS.fontCallout)
                                .foregroundStyle(DS.textPrimary)
                            Text("没有可回收的资源")
                                .font(DS.fontCaption)
                                .foregroundStyle(DS.textSecondary)
                        }

                        Spacer()
                    }
                    .padding(DS.spaceL)
                    .background(DS.success.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: DS.radiusM))
                }
            }
        }
        .modernCard(padding: DS.spaceXL)
    }
}

// MARK: - 磁盘分类卡片

struct DiskCategoryCard: View {
    let icon: String
    let label: String
    let size: UInt64
    let count: Int?
    let color: Color

    var body: some View {
        VStack(spacing: DS.spaceM) {
            ZStack {
                Circle()
                    .fill(color.opacity(0.15))
                    .frame(width: 44, height: 44)

                Image(systemName: icon)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(color)
            }

            VStack(spacing: DS.spaceXS) {
                Text(label)
                    .font(DS.fontCaption2)
                    .foregroundStyle(DS.textSecondary)

                Text(FileSizeFormatter.string(fromBytes: size))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(DS.textPrimary)

                if let count = count {
                    Text("\(count) 个")
                        .font(DS.fontCaption3)
                        .foregroundStyle(DS.textTertiary)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(DS.spaceL)
        .background(color.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: DS.radiusL))
    }
}

// MARK: - 快速清理卡片

struct QuickCleanCard: View {
    let icon: String
    let title: String
    let subtitle: String
    let color: Color
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: DS.spaceM) {
                ZStack {
                    Circle()
                        .fill(color.opacity(0.15))
                        .frame(width: 40, height: 40)

                    Image(systemName: icon)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(color)
                }

                VStack(spacing: DS.spaceXS) {
                    Text(title)
                        .font(DS.fontCaption)
                        .foregroundStyle(DS.textPrimary)

                    Text(subtitle)
                        .font(DS.fontCaption3)
                        .foregroundStyle(DS.textSecondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(DS.spaceL)
            .background(color.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: DS.radiusL))
            .scaleEffect(isHovered ? 1.02 : 1.0)
            .animation(.easeInOut(duration: 0.2), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

// MARK: - 可回收资源行

struct ReclaimableRow: View {
    let icon: String
    let title: String
    let description: String
    let count: Int
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: DS.spaceM) {
            ZStack {
                RoundedRectangle(cornerRadius: DS.radiusS)
                    .fill(DS.warning.opacity(0.15))
                    .frame(width: 36, height: 36)

                Image(systemName: icon)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(DS.warning)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(DS.fontCaption)
                    .foregroundStyle(DS.textPrimary)
                Text(description)
                    .font(DS.fontCaption3)
                    .foregroundStyle(DS.textSecondary)
            }

            Spacer()

            Text("\(count) 个")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(DS.warning)

            Button(action: action) {
                Text("清理")
                    .font(DS.fontCaption)
                    .foregroundStyle(DS.warning)
                    .padding(.horizontal, DS.spaceM)
                    .padding(.vertical, DS.spaceXS)
                    .background(DS.warning.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: DS.radiusS))
            }
            .buttonStyle(.plain)
        }
        .padding(DS.spaceM)
        .background(DS.bgSecondary)
        .clipShape(RoundedRectangle(cornerRadius: DS.radiusM))
        .scaleEffect(isHovered ? 1.02 : 1.0)
        .animation(.easeInOut(duration: 0.2), value: isHovered)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

// MARK: - 镜像标签页

struct DockerImagesTab: View {
    let viewModel: DockerCleanerViewModel

    var body: some View {
        VStack(spacing: 0) {
            // 统计栏
            HStack {
                HStack(spacing: DS.spaceXS) {
                    Image(systemName: "opticaldisc")
                        .font(.system(size: 12))
                        .foregroundStyle(DS.primary)
                    Text("共 \(viewModel.diskUsage?.images.count ?? 0) 个镜像")
                        .font(DS.fontCaption)
                        .foregroundStyle(DS.textSecondary)
                }

                Spacer()

                Text("总大小: \(FileSizeFormatter.string(fromBytes: viewModel.diskUsage?.totalImagesSize ?? 0))")
                    .font(DS.fontCaption)
                    .foregroundStyle(DS.textSecondary)
            }
            .padding(.horizontal, DS.spaceXL)
            .padding(.vertical, DS.spaceM)
            .background(DS.bgSecondary)

            // 镜像列表
            List(viewModel.diskUsage?.images ?? []) { image in
                DockerImageRow(image: image)
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))
        }
    }
}

struct DockerImageRow: View {
    let image: DockerImageDiskInfo

    var body: some View {
        HStack(spacing: DS.spaceM) {
            // 图标
            ZStack {
                RoundedRectangle(cornerRadius: DS.radiusS)
                    .fill(image.isDangling ? DS.danger.opacity(0.15) : DS.primary.opacity(0.15))
                    .frame(width: 32, height: 32)

                Image(systemName: image.isDangling ? "opticaldisc" : "opticaldisc.fill")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(image.isDangling ? DS.danger : DS.primary)
            }

            // 信息
            VStack(alignment: .leading, spacing: 2) {
                Text(image.displayName)
                    .font(DS.fontCaption)
                    .foregroundStyle(DS.textPrimary)
                    .lineLimit(1)

                Text(image.createdSince)
                    .font(DS.fontCaption3)
                    .foregroundStyle(DS.textSecondary)
            }

            Spacer()

            // 标签
            if image.isDangling {
                Text("悬空")
                    .font(DS.fontCaption3)
                    .foregroundStyle(.white)
                    .padding(.horizontal, DS.spaceS)
                    .padding(.vertical, 2)
                    .background(DS.danger)
                    .clipShape(Capsule())
            }

            // 大小
            Text(FileSizeFormatter.string(fromBytes: image.size))
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundStyle(DS.textSecondary)
        }
        .padding(.vertical, DS.spaceXS)
    }
}

// MARK: - 容器标签页

struct DockerContainersTab: View {
    let viewModel: DockerCleanerViewModel

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                HStack(spacing: DS.spaceXS) {
                    Image(systemName: "shippingbox")
                        .font(.system(size: 12))
                        .foregroundStyle(DS.success)
                    Text("共 \(viewModel.diskUsage?.containers.count ?? 0) 个容器")
                        .font(DS.fontCaption)
                        .foregroundStyle(DS.textSecondary)
                }

                Spacer()

                Text("总大小: \(FileSizeFormatter.string(fromBytes: viewModel.diskUsage?.totalContainersSize ?? 0))")
                    .font(DS.fontCaption)
                    .foregroundStyle(DS.textSecondary)
            }
            .padding(.horizontal, DS.spaceXL)
            .padding(.vertical, DS.spaceM)
            .background(DS.bgSecondary)

            List(viewModel.diskUsage?.containers ?? []) { container in
                DockerContainerRow(container: container)
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))
        }
    }
}

struct DockerContainerRow: View {
    let container: DockerContainerDiskInfo

    var body: some View {
        HStack(spacing: DS.spaceM) {
            // 状态指示器
            ZStack {
                RoundedRectangle(cornerRadius: DS.radiusS)
                    .fill(container.isRunning ? DS.success.opacity(0.15) : DS.textTertiary.opacity(0.15))
                    .frame(width: 32, height: 32)

                Image(systemName: container.isRunning ? "shippingbox.fill" : "shippingbox")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(container.isRunning ? DS.success : DS.textTertiary)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(container.name)
                    .font(DS.fontCaption)
                    .foregroundStyle(DS.textPrimary)
                Text(container.image)
                    .font(DS.fontCaption3)
                    .foregroundStyle(DS.textSecondary)
            }

            Spacer()

            // 状态标签
            Text(container.status)
                .font(DS.fontCaption3)
                .foregroundStyle(container.isRunning ? DS.success : DS.textSecondary)
                .padding(.horizontal, DS.spaceS)
                .padding(.vertical, 2)
                .background(container.isRunning ? DS.success.opacity(0.1) : DS.textTertiary.opacity(0.1))
                .clipShape(Capsule())

            if container.size > 0 {
                Text(FileSizeFormatter.string(fromBytes: container.size))
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(DS.textSecondary)
            }
        }
        .padding(.vertical, DS.spaceXS)
    }
}

// MARK: - 卷标签页

struct DockerVolumesTab: View {
    let viewModel: DockerCleanerViewModel

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                HStack(spacing: DS.spaceXS) {
                    Image(systemName: "externaldrive")
                        .font(.system(size: 12))
                        .foregroundStyle(DS.warning)
                    Text("共 \(viewModel.diskUsage?.volumes.count ?? 0) 个卷")
                        .font(DS.fontCaption)
                        .foregroundStyle(DS.textSecondary)
                }

                Spacer()

                Text("总大小: \(FileSizeFormatter.string(fromBytes: viewModel.diskUsage?.totalVolumesSize ?? 0))")
                    .font(DS.fontCaption)
                    .foregroundStyle(DS.textSecondary)
            }
            .padding(.horizontal, DS.spaceXL)
            .padding(.vertical, DS.spaceM)
            .background(DS.bgSecondary)

            List(viewModel.diskUsage?.volumes ?? []) { volume in
                DockerVolumeRow(volume: volume)
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))
        }
    }
}

struct DockerVolumeRow: View {
    let volume: DockerVolumeDiskInfo

    var body: some View {
        HStack(spacing: DS.spaceM) {
            ZStack {
                RoundedRectangle(cornerRadius: DS.radiusS)
                    .fill(DS.warning.opacity(0.15))
                    .frame(width: 32, height: 32)

                Image(systemName: "externaldrive.fill")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(DS.warning)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(volume.name)
                    .font(DS.fontCaption)
                    .foregroundStyle(DS.textPrimary)
                    .lineLimit(1)
                Text(volume.mountpoint)
                    .font(DS.fontCaption3)
                    .foregroundStyle(DS.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()

            Text(volume.driver)
                .font(DS.fontCaption3)
                .foregroundStyle(DS.textSecondary)

            Text(FileSizeFormatter.string(fromBytes: volume.size))
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundStyle(DS.textSecondary)
        }
        .padding(.vertical, DS.spaceXS)
    }
}


// MARK: - 清理建议标签页

struct DockerSuggestionsTab: View {
    let viewModel: DockerCleanerViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: DS.spaceXXL) {
                // VM 磁盘压缩建议
                if let compactSuggestion = viewModel.vmCompactSuggestion {
                    vmCompactSection(suggestion: compactSuggestion)
                }

                // 清理建议列表
                if viewModel.cleanupSuggestions.isEmpty {
                    VStack(spacing: DS.spaceXL) {
                        Spacer()

                        ZStack {
                            Circle()
                                .fill(DS.success.opacity(0.08))
                                .frame(width: 100, height: 100)

                            Image(systemName: "checkmark.circle")
                                .font(.system(size: 40, weight: .ultraLight))
                                .foregroundStyle(DS.success)
                        }

                        VStack(spacing: DS.spaceS) {
                            Text("系统很干净")
                                .font(DS.fontHeadline)
                                .foregroundStyle(DS.textPrimary)
                            Text("没有发现可清理的资源")
                                .font(DS.fontCaption)
                                .foregroundStyle(DS.textSecondary)
                        }

                        Spacer()
                    }
                } else {
                    ForEach(viewModel.cleanupSuggestions) { suggestion in
                        CleanupSuggestionCard(
                            suggestion: suggestion,
                            onClean: {
                                Task {
                                    await handleSuggestionClean(suggestion)
                                }
                            }
                        )
                    }
                }
            }
            .padding(DS.spaceXL)
        }
    }

    private func vmCompactSection(suggestion: VMDiskCompactSuggestion) -> some View {
        VStack(alignment: .leading, spacing: DS.spaceL) {
            HStack {
                Image(systemName: "internaldrive.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(DS.danger)

                Text("VM 磁盘压缩建议")
                    .font(DS.fontHeadline)
                    .foregroundStyle(DS.textPrimary)

                Spacer()
            }

            VStack(spacing: DS.spaceM) {
                HStack {
                    VStack(alignment: .leading, spacing: DS.spaceXS) {
                        Text("当前大小")
                            .font(DS.fontCaption2)
                            .foregroundStyle(DS.textSecondary)
                        Text(FileSizeFormatter.string(fromBytes: suggestion.currentSize))
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(DS.danger)
                    }

                    Spacer()

                    Image(systemName: "arrow.right")
                        .font(.system(size: 20))
                        .foregroundStyle(DS.textTertiary)

                    Spacer()

                    VStack(alignment: .trailing, spacing: DS.spaceXS) {
                        Text("预计压缩后")
                            .font(DS.fontCaption2)
                            .foregroundStyle(DS.textSecondary)
                        Text(FileSizeFormatter.string(fromBytes: suggestion.estimatedAfterCompact))
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(DS.success)
                    }
                }

                HStack {
                    Text("可释放空间")
                        .font(DS.fontCaption)
                        .foregroundStyle(DS.textSecondary)
                    Spacer()
                    Text(FileSizeFormatter.string(fromBytes: suggestion.reclaimableSpace))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.warning)
                }
                .padding(DS.spaceM)
                .background(DS.warning.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: DS.radiusS))
            }

            // 操作步骤
            VStack(alignment: .leading, spacing: DS.spaceS) {
                Text("操作步骤")
                    .font(DS.fontCallout)
                    .foregroundStyle(DS.textPrimary)

                ForEach(Array(suggestion.instructions.enumerated()), id: \.offset) { index, instruction in
                    HStack(alignment: .top, spacing: DS.spaceS) {
                        Text("\(index + 1).")
                            .font(DS.fontCaption)
                            .foregroundStyle(DS.textSecondary)
                            .frame(width: 20, alignment: .leading)

                        Text(instruction)
                            .font(DS.fontCaption)
                            .foregroundStyle(DS.textPrimary)
                    }
                }
            }
        }
        .modernCard(padding: DS.spaceXL)
    }

    private func handleSuggestionClean(_ suggestion: CleanupSuggestion) async {
        switch suggestion.type {
        case .danglingImages:
            await viewModel.pruneDanglingImages()
        case .unusedImages:
            await viewModel.pruneDanglingImages()
        case .stoppedContainers:
            await viewModel.pruneContainers()
        case .unusedVolumes:
            await viewModel.pruneVolumes()
        case .buildCache:
            await viewModel.pruneBuildCache()
        case .largeImages:
            break
        }
    }
}

struct CleanupSuggestionCard: View {
    let suggestion: CleanupSuggestion
    let onClean: () -> Void

    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: DS.spaceL) {
            // 标题行
            HStack {
                Image(systemName: riskIcon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(riskColor)

                VStack(alignment: .leading, spacing: 2) {
                    Text(suggestion.title)
                        .font(DS.fontCallout)
                        .foregroundStyle(DS.textPrimary)
                    Text(suggestion.description)
                        .font(DS.fontCaption)
                        .foregroundStyle(DS.textSecondary)
                }

                Spacer()

                if suggestion.estimatedReclaim > 0 {
                    Text(FileSizeFormatter.string(fromBytes: suggestion.estimatedReclaim))
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.warning)
                }

                Button(action: onClean) {
                    Text("清理")
                        .font(DS.fontCaption)
                        .foregroundStyle(.white)
                        .padding(.horizontal, DS.spaceM)
                        .padding(.vertical, DS.spaceXS)
                        .background(riskColor)
                        .clipShape(RoundedRectangle(cornerRadius: DS.radiusS))
                }
                .buttonStyle(.plain)
            }

            // 展开详情
            if !suggestion.items.isEmpty {
                Button(action: { isExpanded.toggle() }) {
                    HStack {
                        Text("查看详情 (\(suggestion.items.count) 项)")
                            .font(DS.fontCaption3)
                            .foregroundStyle(DS.textSecondary)
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 10))
                            .foregroundStyle(DS.textTertiary)
                    }
                }
                .buttonStyle(.plain)

                if isExpanded {
                    VStack(alignment: .leading, spacing: DS.spaceXS) {
                        ForEach(suggestion.items.prefix(10), id: \.self) { item in
                            HStack {
                                Circle()
                                    .fill(riskColor.opacity(0.3))
                                    .frame(width: 6, height: 6)
                                Text(item)
                                    .font(DS.fontCaption3)
                                    .foregroundStyle(DS.textSecondary)
                                    .lineLimit(1)
                            }
                        }

                        if suggestion.items.count > 10 {
                            Text("... 还有 \(suggestion.items.count - 10) 项")
                                .font(DS.fontCaption3)
                                .foregroundStyle(DS.textTertiary)
                        }
                    }
                    .padding(DS.spaceS)
                    .background(DS.bgSecondary)
                    .clipShape(RoundedRectangle(cornerRadius: DS.radiusS))
                }
            }
        }
        .modernCard(padding: DS.spaceL)
    }

    private var riskIcon: String {
        switch suggestion.risk {
        case .low: return "checkmark.shield"
        case .medium: return "exclamationmark.shield"
        case .high: return "xmark.shield"
        case .info: return "info.circle"
        }
    }

    private var riskColor: Color {
        switch suggestion.risk {
        case .low: return DS.success
        case .medium: return DS.warning
        case .high: return DS.danger
        case .info: return DS.info
        }
    }
}
