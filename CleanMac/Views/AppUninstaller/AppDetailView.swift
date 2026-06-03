import SwiftUI

/// 应用详情视图
struct AppDetailView: View {
    let app: InstalledApp
    @Bindable var viewModel: AppUninstallerViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showUninstallConfirmation = false
    @State private var showCleanConfirmation = false
    @State private var isProcessing = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            // 头部信息
            headerSection

            Divider()
                .opacity(0.5)

            // 关联文件列表
            associatedFilesSection

            Divider()
                .opacity(0.5)

            // 底部操作栏
            bottomToolbar
        }
        .frame(width: 550, height: 600)
        .alert("错误", isPresented: .constant(errorMessage != nil)) {
            Button("确定") { errorMessage = nil }
        } message: {
            if let error = errorMessage {
                Text(error)
            }
        }
        .alert("操作成功", isPresented: $viewModel.showSuccessAlert) {
            Button("确定") { dismiss() }
        } message: {
            Text(viewModel.successMessage)
        }
        .confirmationDialog(
            "确认卸载",
            isPresented: $showUninstallConfirmation
        ) {
            Button("取消", role: .cancel) {}
            Button("卸载", role: .destructive) {
                Task {
                    await performUninstall()
                }
            }
        } message: {
            Text("将卸载 \(app.displayName) 及其所有关联文件。此操作不可撤销。")
        }
        .confirmationDialog(
            "确认清理缓存",
            isPresented: $showCleanConfirmation
        ) {
            Button("取消", role: .cancel) {}
            Button("清理") {
                Task {
                    await performCleanCache()
                }
            }
        } message: {
            Text("将清理 \(app.displayName) 的缓存和日志文件，不会卸载应用。")
        }
    }

    // MARK: - 头部信息
    private var headerSection: some View {
        VStack(spacing: DS.spaceL) {
            HStack {
                // 应用图标
                AppIconView(appPath: app.installPath)
                    .frame(width: 64, height: 64)

                VStack(alignment: .leading, spacing: DS.spaceXS) {
                    Text(app.displayName)
                        .font(DS.fontTitle2)
                        .foregroundStyle(DS.textPrimary)

                    Text(app.id)
                        .font(DS.fontCaption2)
                        .foregroundStyle(DS.textSecondary)

                    Text("版本 \(app.version)")
                        .font(DS.fontCaption2)
                        .foregroundStyle(DS.textSecondary)
                }

                Spacer()
            }

            // 大小信息
            HStack(spacing: DS.spaceL) {
                SizeInfoCard(label: "应用大小", size: app.appSize, color: DS.primary)
                SizeInfoCard(label: "缓存/日志", size: cacheSize, color: DS.warning)
                SizeInfoCard(label: "关联文件", size: app.totalAssociatedSize, color: DS.info)
                SizeInfoCard(label: "总计", size: app.totalSize, color: DS.textPrimary)
            }
        }
        .padding(DS.spaceXL)
    }

    // MARK: - 关联文件列表
    private var associatedFilesSection: some View {
        VStack(alignment: .leading, spacing: DS.spaceM) {
            HStack {
                Text("关联文件 (\(app.associatedFiles.count))")
                    .font(DS.fontHeadline)
                    .foregroundStyle(DS.textPrimary)

                Spacer()

                // 缓存大小统计
                if cacheSize > 0 {
                    Text("可清理 \(FileSizeFormatter.string(fromBytes: cacheSize))")
                        .font(DS.fontCaption)
                        .foregroundStyle(DS.warning)
                }
            }
            .padding(.horizontal, DS.spaceXL)
            .padding(.top, DS.spaceL)

            if app.associatedFiles.isEmpty {
                VStack(spacing: DS.spaceM) {
                    Spacer()
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 36))
                        .foregroundStyle(DS.success)
                    Text("无关联文件")
                        .font(DS.fontBody)
                        .foregroundStyle(DS.textSecondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                List(app.associatedFiles) { file in
                    AssociatedFileRow(file: file)
                }
                .listStyle(.inset(alternatesRowBackgrounds: true))
            }
        }
    }

    // MARK: - 底部工具栏
    private var bottomToolbar: some View {
        HStack(spacing: DS.spaceL) {
            Button("取消") {
                dismiss()
            }
            .buttonStyle(.plain)
            .foregroundStyle(DS.textSecondary)

            Spacer()

            // 清理缓存按钮
            Button {
                showCleanConfirmation = true
            } label: {
                HStack(spacing: DS.spaceS) {
                    if isProcessing {
                        ProgressView()
                            .scaleEffect(0.8)
                    } else {
                        Image(systemName: "trash")
                    }
                    Text("清理缓存")
                }
                .font(DS.fontCallout)
                .foregroundStyle(DS.warning)
                .padding(.horizontal, DS.spaceXL)
                .padding(.vertical, DS.spaceM)
                .background(DS.warning.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: DS.radiusM))
            }
            .buttonStyle(.plain)
            .disabled(isProcessing || cacheSize == 0)

            // 卸载按钮
            Button {
                showUninstallConfirmation = true
            } label: {
                HStack(spacing: DS.spaceS) {
                    if isProcessing {
                        ProgressView()
                            .scaleEffect(0.8)
                            .tint(.white)
                    } else {
                        Image(systemName: "trash.fill")
                    }
                    Text("卸载应用")
                }
                .font(DS.fontCallout)
                .foregroundStyle(.white)
                .padding(.horizontal, DS.spaceXL)
                .padding(.vertical, DS.spaceM)
                .background(DS.gradientDanger)
                .clipShape(RoundedRectangle(cornerRadius: DS.radiusM))
                .shadow(color: DS.danger.opacity(0.3), radius: 8, x: 0, y: 4)
            }
            .buttonStyle(.plain)
            .disabled(isProcessing)
        }
        .padding(DS.spaceXL)
        .background(.ultraThinMaterial)
    }

    // MARK: - 计算属性

    private var cacheSize: UInt64 {
        app.associatedFiles
            .filter { $0.fileType == .cache || $0.fileType == .log || $0.fileType == .httpStorage }
            .reduce(0) { $0 + $1.sizeInBytes }
    }

    // MARK: - 操作方法

    private func performCleanCache() async {
        isProcessing = true
        errorMessage = nil

        let cleanedBytes = await viewModel.cleanAppCache(app)

        isProcessing = false
        viewModel.successMessage = "已清理 \(app.displayName) 的缓存，释放 \(FileSizeFormatter.string(fromBytes: cleanedBytes)) 空间"
        viewModel.showSuccessAlert = true
    }

    private func performUninstall() async {
        isProcessing = true
        errorMessage = nil

        do {
            try await viewModel.uninstallApp(app)
        } catch {
            errorMessage = error.localizedDescription
            isProcessing = false
        }
    }
}

// MARK: - 大小信息卡片

struct SizeInfoCard: View {
    let label: String
    let size: UInt64
    let color: Color

    var body: some View {
        VStack(spacing: DS.spaceXS) {
            Text(label)
                .font(DS.fontCaption3)
                .foregroundStyle(DS.textSecondary)

            Text(FileSizeFormatter.string(fromBytes: size))
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
        .padding(DS.spaceS)
        .background(color.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: DS.radiusS))
    }
}

// MARK: - 关联文件行

struct AssociatedFileRow: View {
    let file: AssociatedFile

    var body: some View {
        HStack(spacing: DS.spaceM) {
            // 类型图标
            ZStack {
                RoundedRectangle(cornerRadius: DS.radiusS)
                    .fill(fileTypeColor.opacity(0.15))
                    .frame(width: 28, height: 28)

                Image(systemName: file.fileType.icon)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(fileTypeColor)
            }

            // 文件信息
            VStack(alignment: .leading, spacing: 2) {
                Text(file.path.lastPathComponent)
                    .font(DS.fontCaption)
                    .foregroundStyle(DS.textPrimary)
                    .lineLimit(1)

                Text(file.fileType.displayName)
                    .font(DS.fontCaption3)
                    .foregroundStyle(DS.textSecondary)
            }

            Spacer()

            // 大小
            Text(FileSizeFormatter.string(fromBytes: file.sizeInBytes))
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(DS.textSecondary)

            // 安全级别
            Circle()
                .fill(file.safetyLevel.color)
                .frame(width: 8, height: 8)
        }
        .padding(.vertical, DS.spaceXS)
    }

    private var fileTypeColor: Color {
        switch file.fileType {
        case .cache: return DS.warning
        case .log: return DS.info
        case .preference: return DS.primary
        case .container: return DS.success
        case .savedState: return .purple
        case .launchAgent: return .orange
        case .support: return .cyan
        case .httpStorage: return .blue
        case .cookie: return .green
        case .groupContainer: return .indigo
        }
    }
}
