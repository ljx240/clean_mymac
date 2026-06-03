import SwiftUI

/// 垃圾扫描结果区域 - 专业美术级 UI
struct JunkResultsSection: View {
    @Bindable var viewModel: JunkCleanerViewModel
    @State private var showCleanConfirmation = false
    @State private var cleanupReport: CleanupReport?
    @State private var showCleanupReport = false

    var body: some View {
        VStack(spacing: 0) {
            // MARK: - 统计头部
            resultsHeader

            Divider()
                .opacity(0.5)

            // MARK: - 结果列表
            List {
                ForEach(JunkCategory.allCases) { category in
                    let items = viewModel.groupedResults[category] ?? []
                    if !items.isEmpty {
                        JunkCategorySection(
                            category: category,
                            items: items,
                            onSelectCategory: { selected in
                                viewModel.selectCategory(category, selected: selected)
                            },
                            onToggleItem: { item in
                                if let index = viewModel.results.firstIndex(where: { $0.id == item.id }) {
                                    viewModel.results[index].isSelected.toggle()
                                }
                            }
                        )
                    }
                }
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))

            Divider()
                .opacity(0.5)

            // MARK: - 底部工具栏
            bottomToolbar
        }
        .confirmationDialog(
            "确认清理",
            isPresented: $showCleanConfirmation
        ) {
            Button("取消", role: .cancel) {}
            Button("移到废纸篓") {
                Task {
                    if let report = await viewModel.cleanSelected() {
                        cleanupReport = report
                        showCleanupReport = true
                    }
                }
            }
        } message: {
            Text("将 \(viewModel.selectedResults.count) 个项目移到废纸篓，释放 \(FileSizeFormatter.string(fromBytes: viewModel.selectedSize)) 空间")
        }
        .alert("清理完成", isPresented: $showCleanupReport) {
            Button("确定") {}
        } message: {
            if let report = cleanupReport {
                Text("已清理 \(report.itemsCleaned) 个项目，释放 \(FileSizeFormatter.string(fromBytes: report.bytesReclaimed)) 空间")
            }
        }
    }

    // MARK: - 统计头部
    private var resultsHeader: some View {
        HStack(spacing: DS.spaceXL) {
            // 发现的垃圾
            ResultStatCard(
                icon: "trash.fill",
                label: "发现垃圾",
                value: FileSizeFormatter.string(fromBytes: viewModel.results.reduce(0) { $0 + $1.sizeInBytes }),
                color: DS.danger
            )

            // 已选中
            ResultStatCard(
                icon: "checkmark.circle.fill",
                label: "已选中",
                value: "\(viewModel.selectedResults.count) 项",
                color: DS.primary
            )

            // 可释放
            ResultStatCard(
                icon: "internaldrive.fill",
                label: "可释放",
                value: FileSizeFormatter.string(fromBytes: viewModel.selectedSize),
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
            // 全选按钮
            Button(action: { viewModel.toggleSelectAll() }) {
                HStack(spacing: DS.spaceXS) {
                    Image(systemName: viewModel.results.allSatisfy { $0.isSelected } ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 14))
                    Text(viewModel.results.allSatisfy { $0.isSelected } ? "取消全选" : "全选")
                        .font(.system(size: 13, weight: .medium))
                }
                .foregroundStyle(DS.textSecondary)
            }
            .buttonStyle(.plain)

            Spacer()

            // 选中信息
            HStack(spacing: DS.spaceS) {
                Text("已选 \(viewModel.selectedResults.count) 项")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(DS.textSecondary)

                Text("·")
                    .foregroundStyle(DS.textTertiary)

                Text(FileSizeFormatter.string(fromBytes: viewModel.selectedSize))
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(DS.primary)
            }

            // 清理按钮
            Button {
                showCleanConfirmation = true
            } label: {
                HStack(spacing: DS.spaceS) {
                    Image(systemName: "trash.fill")
                        .font(.system(size: 14, weight: .semibold))
                    Text("清理")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, DS.spaceXL)
                .padding(.vertical, DS.spaceM)
                .background(viewModel.selectedResults.count > 0 ? AnyShapeStyle(DS.gradientDanger) : AnyShapeStyle(DS.bgTertiary))
                .clipShape(RoundedRectangle(cornerRadius: DS.radiusM))
                .shadow(
                    color: viewModel.selectedResults.count > 0 ? DS.danger.opacity(0.3) : .clear,
                    radius: 8, x: 0, y: 4
                )
            }
            .buttonStyle(.plain)
            .disabled(viewModel.selectedResults.isEmpty)
            .hoverEffect()
        }
        .padding(.horizontal, DS.spaceXXXL)
        .padding(.vertical, DS.spaceL)
        .background(.ultraThinMaterial)
    }
}

// MARK: - 结果统计卡片

struct ResultStatCard: View {
    let icon: String
    let label: String
    let value: String
    let color: Color

    var body: some View {
        HStack(spacing: DS.spaceM) {
            ZStack {
                Circle()
                    .fill(color.opacity(0.15))
                    .frame(width: 40, height: 40)

                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(color)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(DS.textTertiary)

                Text(value)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(DS.textPrimary)
            }
        }
    }
}

// MARK: - 垃圾类别分组

struct JunkCategorySection: View {
    let category: JunkCategory
    let items: [JunkScanResult]
    let onSelectCategory: (Bool) -> Void
    let onToggleItem: (JunkScanResult) -> Void

    private var totalSize: UInt64 {
        items.reduce(0) { $0 + $1.sizeInBytes }
    }

    var body: some View {
        DisclosureGroup {
            ForEach(items) { item in
                JunkItemRowView(item: item) {
                    onToggleItem(item)
                }
            }
        } label: {
            HStack(spacing: DS.spaceM) {
                // 类别图标
                ZStack {
                    RoundedRectangle(cornerRadius: DS.radiusS)
                        .fill(DS.primary.opacity(0.1))
                        .frame(width: 32, height: 32)

                    Image(systemName: category.icon)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(DS.primary)
                }

                // 类别名称
                Text(category.displayName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(DS.textPrimary)

                Spacer()

                // 数量
                Text("\(items.count)")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, DS.spaceS)
                    .padding(.vertical, DS.spaceXS)
                    .background(DS.primary.opacity(0.8))
                    .clipShape(Capsule())

                // 大小
                Text(FileSizeFormatter.string(fromBytes: totalSize))
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(DS.textSecondary)

                // 全选按钮
                Button(action: {
                    let allSelected = items.allSatisfy { $0.isSelected }
                    onSelectCategory(!allSelected)
                }) {
                    Image(systemName: items.allSatisfy { $0.isSelected } ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 16))
                        .foregroundStyle(items.allSatisfy { $0.isSelected } ? DS.primary : DS.textTertiary)
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, DS.spaceXS)
        }
    }
}

// MARK: - 垃圾项行视图

struct JunkItemRowView: View {
    let item: JunkScanResult
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: DS.spaceM) {
            // 复选框
            Button(action: onToggle) {
                Image(systemName: item.isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 16))
                    .foregroundStyle(item.isSelected ? DS.primary : DS.textTertiary)
            }
            .buttonStyle(.plain)

            // 安全级别指示器
            Circle()
                .fill(item.safetyLevel.color)
                .frame(width: 8, height: 8)

            // 文件信息
            VStack(alignment: .leading, spacing: 2) {
                Text(item.displayName)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(DS.textPrimary)
                    .lineLimit(1)

                Text(item.filePath.path)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(DS.textTertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()

            // 大小和日期
            VStack(alignment: .trailing, spacing: 2) {
                Text(FileSizeFormatter.string(fromBytes: item.sizeInBytes))
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(DS.textPrimary)

                if let date = item.lastModified {
                    Text(date.relativeDescription)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(DS.textTertiary)
                }
            }
        }
        .padding(.vertical, DS.spaceXS)
    }
}
