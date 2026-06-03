import SwiftUI

/// 系统垃圾清理视图 - 专业美术级 UI
struct JunkCleanerView: View {
    @State private var viewModel = JunkCleanerViewModel()

    var body: some View {
        VStack(spacing: 0) {
            // MARK: - 顶部标题区
            headerSection

            Divider()
                .opacity(0.5)

            // MARK: - 内容区域 - 使用 ZStack 保持布局稳定
            ZStack {
                // MARK: - 扫描进度
                if viewModel.isScanning {
                    ScanProgressSection(progress: viewModel.progress)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                // MARK: - 扫描结果
                if !viewModel.isScanning && !viewModel.results.isEmpty {
                    JunkResultsSection(viewModel: viewModel)
                        .transition(.opacity)
                }

                // MARK: - 空状态
                if !viewModel.isScanning && viewModel.results.isEmpty && viewModel.hasScanned {
                    EmptyResultsView()
                        .transition(.scale.combined(with: .opacity))
                }

                // MARK: - 初始状态
                if !viewModel.isScanning && !viewModel.hasScanned {
                    InitialScanView {
                        Task { await viewModel.startScan() }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.easeInOut(duration: 0.3), value: viewModel.isScanning)
            .animation(.easeInOut(duration: 0.3), value: viewModel.hasScanned)
        }
    }

    // MARK: - 标题区
    private var headerSection: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: DS.spaceS) {
                Text("系统清理")
                    .font(DS.fontTitle)
                    .foregroundStyle(DS.textPrimary)

                Text("清理缓存、日志、临时文件等系统垃圾")
                    .font(DS.fontBody)
                    .foregroundStyle(DS.textSecondary)
            }

            Spacer()

            // 复用 ScanButtonView
            ScanButtonView(isScanning: viewModel.isScanning) {
                Task { await viewModel.startScan() }
            }
        }
        .padding(.horizontal, DS.spaceXXXL)
        .padding(.vertical, DS.spaceXL)
    }
}

// MARK: - 扫描进度区域

struct ScanProgressSection: View {
    let progress: ScanProgress

    var body: some View {
        VStack(spacing: DS.spaceL) {
            // 进度条
            VStack(spacing: DS.spaceS) {
                HStack {
                    Text(progress.phase)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(DS.textPrimary)

                    Spacer()

                    Text("\(Int(progress.fractionComplete * 100))%")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.primary)
                }

                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(DS.bgTertiary)
                            .frame(height: 8)

                        RoundedRectangle(cornerRadius: 6)
                            .fill(DS.gradientPrimary)
                            .frame(width: geometry.size.width * progress.fractionComplete, height: 8)
                            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: progress.fractionComplete)
                    }
                }
                .frame(height: 8)
            }

            // 统计信息
            HStack(spacing: DS.spaceXXL) {
                ScanStatItem(
                    icon: "doc.fill",
                    label: "已扫描",
                    value: "\(progress.filesScanned) 个文件"
                )

                ScanStatItem(
                    icon: "externaldrive.fill",
                    label: "发现",
                    value: FileSizeFormatter.string(fromBytes: progress.totalBytesFound)
                )

                if !progress.currentDirectory.isEmpty {
                    ScanStatItem(
                        icon: "folder.fill",
                        label: "当前目录",
                        value: URL(fileURLWithPath: progress.currentDirectory).lastPathComponent
                    )
                }
            }
        }
        .padding(.horizontal, DS.spaceXXXL)
        .padding(.vertical, DS.spaceXL)
        .background(DS.bgSecondary)
    }
}

struct ScanStatItem: View {
    let icon: String
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: DS.spaceS) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundStyle(DS.primary)

            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(DS.textTertiary)

                Text(value)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(DS.textPrimary)
                    .lineLimit(1)
            }
        }
    }
}

// MARK: - 初始扫描视图

struct InitialScanView: View {
    let onScan: () -> Void

    var body: some View {
        VStack(spacing: DS.spaceXXL) {
            Spacer()

            // 图标
            ZStack {
                Circle()
                    .fill(DS.primary.opacity(0.1))
                    .frame(width: 120, height: 120)

                Circle()
                    .fill(DS.primary.opacity(0.05))
                    .frame(width: 160, height: 160)

                Image(systemName: "sparkle.magnifyingglass")
                    .font(.system(size: 48, weight: .light))
                    .foregroundStyle(DS.primary)
            }

            VStack(spacing: DS.spaceM) {
                Text("准备清理系统垃圾")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(DS.textPrimary)

                Text("扫描缓存、日志、临时文件等，\n释放磁盘空间，提升系统性能")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(DS.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }

            Button(action: onScan) {
                HStack(spacing: DS.spaceS) {
                    Image(systemName: "sparkle.magnifyingglass")
                        .font(.system(size: 18, weight: .semibold))
                    Text("开始扫描")
                        .font(.system(size: 18, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, DS.spaceXXXL)
                .padding(.vertical, DS.spaceXL)
                .background(DS.gradientPrimary)
                .clipShape(RoundedRectangle(cornerRadius: DS.radiusL))
                .shadow(color: DS.primary.opacity(0.4), radius: 12, x: 0, y: 6)
            }
            .buttonStyle(.plain)
            .hoverEffect()

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 空结果视图

struct EmptyResultsView: View {
    var body: some View {
        VStack(spacing: DS.spaceXL) {
            Spacer()

            ZStack {
                Circle()
                    .fill(DS.success.opacity(0.1))
                    .frame(width: 100, height: 100)

                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(DS.success)
            }

            VStack(spacing: DS.spaceS) {
                Text("系统很干净！")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(DS.textPrimary)

                Text("未发现可清理的垃圾文件")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(DS.textSecondary)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}
