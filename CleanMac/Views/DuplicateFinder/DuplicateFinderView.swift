import SwiftUI

/// 重复文件查找视图
struct DuplicateFinderView: View {
    @State private var viewModel = DuplicateFinderViewModel()

    var body: some View {
        VStack(spacing: 0) {
            // 顶部工具栏
            headerSection

            // 扫描配置（只在未扫描时显示）
            if !viewModel.isScanning && !viewModel.hasScanned {
                ScanConfigSection(viewModel: viewModel)
            }

            Divider()
                .opacity(0.5)

            // 内容区域
            ZStack {
                if viewModel.isScanning {
                    scanningView
                } else if viewModel.hasScanned {
                    DuplicateResultsSection(viewModel: viewModel)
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
                Text("重复文件查找")
                    .font(DS.fontTitle)
                    .foregroundStyle(DS.textPrimary)

                Text("查找并清理重复文件，释放磁盘空间")
                    .font(DS.fontBody)
                    .foregroundStyle(DS.textSecondary)
            }

            Spacer()

            ScanButtonView(isScanning: viewModel.isScanning) {
                Task {
                    await viewModel.startScan()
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
        .frame(maxWidth: .infinity)
    }

    // MARK: - 空状态
    private var emptyStateView: some View {
        VStack(spacing: DS.spaceXXL) {
            Spacer()

            ZStack {
                Circle()
                    .fill(DS.warning.opacity(0.1))
                    .frame(width: 120, height: 120)

                Circle()
                    .fill(DS.warning.opacity(0.05))
                    .frame(width: 160, height: 160)

                Image(systemName: "doc.on.doc")
                    .font(.system(size: 48, weight: .light))
                    .foregroundStyle(DS.warning)
            }

            VStack(spacing: DS.spaceM) {
                Text("查找重复文件")
                    .font(DS.fontTitle2)
                    .foregroundStyle(DS.textPrimary)

                Text("扫描并找出重复的文件，\n释放宝贵的磁盘空间")
                    .font(DS.fontBody)
                    .foregroundStyle(DS.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 扫描配置区域

struct ScanConfigSection: View {
    @Bindable var viewModel: DuplicateFinderViewModel

    var body: some View {
        VStack(spacing: DS.spaceL) {
            HStack(spacing: DS.spaceXL) {
                // 最小文件大小
                VStack(alignment: .leading, spacing: DS.spaceXS) {
                    Text("最小文件大小")
                        .font(DS.fontCaption2)
                        .foregroundStyle(DS.textSecondary)
                    HStack {
                        Slider(value: $viewModel.minimumSizeMB, in: 1...1000, step: 10)
                            .frame(width: 200)
                        Text("\(Int(viewModel.minimumSizeMB)) MB")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundStyle(DS.textPrimary)
                            .frame(width: 60)
                    }
                }

                // 扫描范围
                VStack(alignment: .leading, spacing: DS.spaceXS) {
                    Text("扫描范围")
                        .font(DS.fontCaption2)
                        .foregroundStyle(DS.textSecondary)
                    Picker("范围", selection: $viewModel.scanScope) {
                        ForEach(ScanScope.allCases) { scope in
                            Text(scope.displayName).tag(scope)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 240)
                }
            }
        }
        .padding(DS.spaceL)
        .background(DS.bgSecondary)
    }
}

// MARK: - 扫描范围

enum ScanScope: String, CaseIterable, Identifiable {
    case home
    case applications
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .home: return "用户目录"
        case .applications: return "应用程序"
        case .custom: return "自定义"
        }
    }
}

// MARK: - 重复结果区域

struct DuplicateResultsSection: View {
    @Bindable var viewModel: DuplicateFinderViewModel
    @State private var showCleanConfirmation = false

    var body: some View {
        VStack(spacing: 0) {
            // 统计信息
            resultsHeader

            Divider()
                .opacity(0.5)

            // 重复文件组列表
            if viewModel.duplicateGroups.isEmpty {
                VStack(spacing: DS.spaceL) {
                    Spacer()
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(DS.success)
                    Text("未发现重复文件")
                        .font(DS.fontHeadline)
                        .foregroundStyle(DS.textPrimary)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                List {
                    ForEach(viewModel.duplicateGroups) { group in
                        DuplicateGroupSection(group: group, viewModel: viewModel)
                    }
                }
                .listStyle(.inset(alternatesRowBackgrounds: true))
            }

            Divider()
                .opacity(0.5)

            // 底部工具栏
            bottomToolbar
        }
        .confirmationDialog(
            "确认删除",
            isPresented: $showCleanConfirmation
        ) {
            Button("取消", role: .cancel) {}
            Button("移到废纸篓") {
                Task {
                    await viewModel.deleteSelected()
                }
            }
        } message: {
            Text("将删除 \(viewModel.selectedCount) 个重复文件，释放 \(FileSizeFormatter.string(fromBytes: viewModel.selectedWastedSpace)) 空间")
        }
    }

    // MARK: - 统计头部
    private var resultsHeader: some View {
        HStack(spacing: DS.spaceXL) {
            ResultStatCard(
                icon: "doc.on.doc",
                label: "重复组",
                value: "\(viewModel.duplicateGroups.count) 组",
                color: DS.warning
            )

            ResultStatCard(
                icon: "checkmark.circle.fill",
                label: "已选中",
                value: "\(viewModel.selectedCount) 项",
                color: DS.primary
            )

            ResultStatCard(
                icon: "internaldrive.fill",
                label: "可释放",
                value: FileSizeFormatter.string(fromBytes: viewModel.selectedWastedSpace),
                color: DS.success
            )

            Spacer()
        }
        .padding(.horizontal, DS.spaceXXXL)
        .padding(.vertical, DS.spaceL)
        .background(DS.bgSecondary)
    }

    // MARK: - 底部工具栏
    private var bottomToolbar: some View {
        HStack(spacing: DS.spaceL) {
            // 智能选择按钮
            Button(action: { viewModel.autoSelectDuplicates() }) {
                HStack(spacing: DS.spaceXS) {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 14))
                    Text("智能选择")
                        .font(DS.fontCaption)
                }
                .foregroundStyle(DS.textSecondary)
            }
            .buttonStyle(.plain)

            Spacer()

            // 选中信息
            HStack(spacing: DS.spaceS) {
                Text("已选 \(viewModel.selectedCount) 项")
                    .font(DS.fontCaption)
                    .foregroundStyle(DS.textSecondary)

                Text("·")
                    .foregroundStyle(DS.textTertiary)

                Text(FileSizeFormatter.string(fromBytes: viewModel.selectedWastedSpace))
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(DS.primary)
            }

            // 删除按钮
            Button {
                showCleanConfirmation = true
            } label: {
                HStack(spacing: DS.spaceS) {
                    Image(systemName: "trash.fill")
                        .font(.system(size: 14, weight: .semibold))
                    Text("删除选中")
                        .font(DS.fontCaption)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, DS.spaceXL)
                .padding(.vertical, DS.spaceM)
                .background(viewModel.selectedCount > 0 ? AnyShapeStyle(DS.gradientDanger) : AnyShapeStyle(DS.bgTertiary))
                .clipShape(RoundedRectangle(cornerRadius: DS.radiusM))
                .shadow(
                    color: viewModel.selectedCount > 0 ? DS.danger.opacity(0.3) : .clear,
                    radius: 8, x: 0, y: 4
                )
            }
            .buttonStyle(.plain)
            .disabled(viewModel.selectedCount == 0)
            .hoverEffect()
        }
        .padding(.horizontal, DS.spaceXXXL)
        .padding(.vertical, DS.spaceL)
        .background(.ultraThinMaterial)
    }
}

// MARK: - 重复文件组分组视图

struct DuplicateGroupSection: View {
    let group: DuplicateGroup
    @Bindable var viewModel: DuplicateFinderViewModel
    @State private var isExpanded = true

    var body: some View {
        Section {
            if isExpanded {
                ForEach(group.files) { file in
                    DuplicateFileRow(
                        file: file,
                        isRecommended: group.recommendedKeepIndex != nil &&
                            group.files.firstIndex(where: { $0.id == file.id }) == group.recommendedKeepIndex
                    ) {
                        viewModel.toggleFileSelection(groupID: group.id, fileID: file.id)
                    }
                }
            }
        } header: {
            Button(action: {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isExpanded.toggle()
                }
            }) {
                HStack(spacing: DS.spaceM) {
                    // 展开/折叠图标
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(DS.textTertiary)
                        .frame(width: 16)

                    // 文件名
                    Text(group.files.first?.path.lastPathComponent ?? "未知文件")
                        .font(DS.fontCallout)
                        .foregroundStyle(DS.textPrimary)

                    // 副本数量
                    Text("\(group.files.count) 个副本")
                        .font(DS.fontCaption3)
                        .foregroundStyle(.white)
                        .padding(.horizontal, DS.spaceS)
                        .padding(.vertical, 2)
                        .background(DS.warning.opacity(0.8))
                        .clipShape(Capsule())

                    // 每个文件大小
                    Text(FileSizeFormatter.string(fromBytes: group.fileSize))
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(DS.textSecondary)

                    Spacer()

                    // 浪费空间
                    Text("浪费 \(FileSizeFormatter.string(fromBytes: group.totalWastedSpace))")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(DS.warning)
                }
                .padding(.vertical, DS.spaceXS)
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - 重复文件行

struct DuplicateFileRow: View {
    let file: DuplicateFile
    let isRecommended: Bool
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: DS.spaceM) {
            // 选中按钮
            Button(action: onToggle) {
                Image(systemName: file.isMarkedForDeletion ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18))
                    .foregroundStyle(file.isMarkedForDeletion ? DS.danger : DS.textTertiary)
            }
            .buttonStyle(.plain)

            // 推荐保留标记
            if isRecommended {
                Image(systemName: "star.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.yellow)
            }

            // 文件信息
            VStack(alignment: .leading, spacing: 2) {
                Text(file.path.lastPathComponent)
                    .font(DS.fontCaption)
                    .foregroundStyle(DS.textPrimary)
                    .lineLimit(1)

                Text(file.path.path)
                    .font(DS.fontCaption3)
                    .foregroundStyle(DS.textTertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()

            // 大小和日期
            VStack(alignment: .trailing, spacing: 2) {
                Text(FileSizeFormatter.string(fromBytes: file.sizeInBytes))
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(DS.textPrimary)

                Text(file.lastModified.relativeDescription)
                    .font(DS.fontCaption3)
                    .foregroundStyle(DS.textTertiary)
            }
        }
        .padding(.vertical, DS.spaceXS)
    }
}
