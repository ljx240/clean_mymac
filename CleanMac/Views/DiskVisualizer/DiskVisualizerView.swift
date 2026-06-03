import SwiftUI

/// 磁盘可视化视图
struct DiskVisualizerView: View {
    @State private var viewModel = DiskVisualizerViewModel()

    var body: some View {
        VStack(spacing: 0) {
            // 顶部工具栏
            headerSection

            Divider()
                .opacity(0.5)

            // 内容区域
            Group {
                if viewModel.isScanning {
                    scanningView
                } else if let rootNode = viewModel.rootNode, viewModel.hasScanned {
                    scannedContentView(rootNode: rootNode)
                } else {
                    emptyStateView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: - 标题区
    private var headerSection: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: DS.spaceS) {
                Text("磁盘分析")
                    .font(DS.fontTitle)
                    .foregroundStyle(DS.textPrimary)

                Text("可视化磁盘空间使用情况")
                    .font(DS.fontBody)
                    .foregroundStyle(DS.textSecondary)
            }

            Spacer()

            HStack(spacing: DS.spaceL) {
                Picker("视图", selection: $viewModel.viewMode) {
                    ForEach(ViewMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 200)

                ScanButtonView(isScanning: viewModel.isScanning) {
                    Task {
                        await viewModel.startScan()
                    }
                }
            }
        }
        .padding(.horizontal, DS.spaceXXXL)
        .padding(.vertical, DS.spaceXL)
    }

    // MARK: - 扫描中视图
    private var scanningView: some View {
        VStack(spacing: DS.spaceXL) {
            Spacer()

            ZStack {
                Circle()
                    .stroke(DS.bgTertiary, lineWidth: 8)
                    .frame(width: 80, height: 80)

                Circle()
                    .trim(from: 0, to: viewModel.progress.fractionComplete)
                    .stroke(DS.gradientPrimary, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .frame(width: 80, height: 80)
                    .rotationEffect(.degrees(-90))
                    .animation(.spring(response: 0.5, dampingFraction: 0.8), value: viewModel.progress.fractionComplete)

                Text("\(Int(viewModel.progress.fractionComplete * 100))%")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(DS.textPrimary)
            }

            VStack(spacing: DS.spaceS) {
                Text(viewModel.progress.phase)
                    .font(DS.fontHeadline)
                    .foregroundStyle(DS.textPrimary)

                Text("已扫描 \(viewModel.progress.filesScanned) 个文件")
                    .font(DS.fontCaption)
                    .foregroundStyle(DS.textSecondary)
            }

            Spacer()
        }
    }

    // MARK: - 扫描完成内容
    private func scannedContentView(rootNode: DirectoryNode) -> some View {
        VStack(spacing: 0) {
            // 面包屑导航
            if !viewModel.currentPath.isEmpty {
                BreadcrumbView(path: viewModel.currentPath) { index in
                    viewModel.navigateToBreadcrumb(index: index)
                }
                .padding(.horizontal, DS.spaceXXXL)
                .padding(.vertical, DS.spaceM)
            }

            // 可视化区域
            GeometryReader { geometry in
                let size = geometry.size
                if size.width > 10 && size.height > 10 {
                    if viewModel.viewMode == .treemap {
                        TreemapChartView(
                            node: rootNode,
                            size: size,
                            onNodeSelected: { node in
                                viewModel.selectNode(node)
                            }
                        )
                    } else {
                        SunburstChartView(
                            node: rootNode,
                            size: size,
                            onNodeSelected: { node in
                                viewModel.selectNode(node)
                            }
                        )
                    }
                } else {
                    Color.clear
                }
            }
            .frame(minHeight: 300)

            Divider()
                .opacity(0.5)

            // 详情面板
            if let selectedNode = viewModel.selectedNode {
                NodeDetailView(node: selectedNode)
            } else {
                // 根节点详情
                NodeDetailView(node: rootNode)
            }
        }
    }

    // MARK: - 空状态
    private var emptyStateView: some View {
        VStack(spacing: DS.spaceXXL) {
            Spacer()

            ZStack {
                Circle()
                    .fill(DS.primary.opacity(0.1))
                    .frame(width: 120, height: 120)

                Circle()
                    .fill(DS.primary.opacity(0.05))
                    .frame(width: 160, height: 160)

                Image(systemName: "chart.pie")
                    .font(.system(size: 48, weight: .light))
                    .foregroundStyle(DS.primary)
            }

            VStack(spacing: DS.spaceM) {
                Text("分析磁盘空间")
                    .font(DS.fontTitle2)
                    .foregroundStyle(DS.textPrimary)

                Text("点击扫描按钮开始分析磁盘空间使用情况")
                    .font(DS.fontBody)
                    .foregroundStyle(DS.textSecondary)
                    .multilineTextAlignment(.center)
            }

            Spacer()
        }
    }
}

// MARK: - 面包屑导航视图

struct BreadcrumbView: View {
    let path: [String]
    let onNavigate: (Int) -> Void

    var body: some View {
        HStack(spacing: DS.spaceXS) {
            ForEach(Array(path.enumerated()), id: \.offset) { index, component in
                if index > 0 {
                    Image(systemName: "chevron.right")
                        .font(DS.fontCaption3)
                        .foregroundStyle(DS.textTertiary)
                }

                Button(action: { onNavigate(index) }) {
                    Text(component)
                        .font(DS.fontCaption)
                        .foregroundStyle(index == path.count - 1 ? DS.textPrimary : DS.primary)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - 节点详情视图

struct NodeDetailView: View {
    let node: DirectoryNode

    var body: some View {
        VStack(spacing: DS.spaceM) {
            HStack {
                VStack(alignment: .leading, spacing: DS.spaceXS) {
                    Text(node.name)
                        .font(DS.fontHeadline)
                        .foregroundStyle(DS.textPrimary)
                    Text(node.url.path)
                        .font(DS.fontCaption2)
                        .foregroundStyle(DS.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: DS.spaceXS) {
                    Text(FileSizeFormatter.string(fromBytes: node.totalSize))
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.textPrimary)
                    Text("\(node.fileCount) 个文件")
                        .font(DS.fontCaption2)
                        .foregroundStyle(DS.textSecondary)
                }
            }

            // 文件类型分布
            if !node.fileTypes.isEmpty {
                HStack(spacing: DS.spaceM) {
                    ForEach(node.fileTypes.sorted(by: { $0.value > $1.value }).prefix(5), id: \.key) { ext, size in
                        HStack(spacing: DS.spaceXS) {
                            Circle()
                                .fill(colorForExtension(ext))
                                .frame(width: 8, height: 8)
                            Text(".\(ext)")
                                .font(DS.fontCaption2)
                                .foregroundStyle(DS.textSecondary)
                            Text(FileSizeFormatter.shortString(fromBytes: size))
                                .font(.system(size: 12, weight: .medium, design: .monospaced))
                                .foregroundStyle(DS.textTertiary)
                        }
                    }
                }
            }
        }
        .padding(DS.spaceL)
        .background(.regularMaterial)
    }

    private func colorForExtension(_ ext: String) -> Color {
        let colors: [Color] = [.blue, .green, .orange, .purple, .pink, .cyan, .yellow]
        var hash: Int = 0
        for char in ext.utf8 {
            hash = (hash &* 31) &+ Int(char)
        }
        return colors[abs(hash) % colors.count]
    }
}
