import SwiftUI

/// 仪表盘视图 - 专业美术级 UI 设计
struct DashboardView: View {
    @Environment(AppState.self) private var appState
    @State private var isLoaded = false

    var body: some View {
        ScrollView {
            VStack(spacing: DS.spaceXXXL) {
                // MARK: - 顶部标题区
                headerSection

                // MARK: - 磁盘空间卡片
                if let diskUsage = appState.diskUsage {
                    DiskSpaceCard(diskUsage: diskUsage)
                        .fadeIn(delay: 0.1)
                }

                // MARK: - 快速操作区
                quickActionsSection
                    .fadeIn(delay: 0.2)

                // MARK: - 系统信息区
                SystemInfoCard()
                    .fadeIn(delay: 0.3)

                Spacer()
            }
            .padding(.horizontal, DS.spaceXXXL)
            .padding(.top, DS.spaceXL)
            .padding(.bottom, DS.spaceXXXL)
        }
        .onAppear {
            appState.refreshDiskUsage()
            withAnimation(.easeInOut(duration: 0.6)) {
                isLoaded = true
            }
        }
    }

    // MARK: - 标题区
    private var headerSection: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: DS.spaceS) {
                Text("CleanMac")
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundStyle(DS.textPrimary)

                Text("Apple Silicon 专属清理工具")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(DS.textSecondary)
            }

            Spacer()

            // 刷新按钮
            Button(action: { appState.refreshDiskUsage() }) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(DS.textSecondary)
                    .frame(width: 40, height: 40)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .hoverEffect()
        }
    }

    // MARK: - 快速操作区
    private var quickActionsSection: some View {
        VStack(alignment: .leading, spacing: DS.spaceL) {
            Text("快速操作")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(DS.textPrimary)

            LazyVGrid(columns: [
                GridItem(.flexible(), spacing: DS.spaceL),
                GridItem(.flexible(), spacing: DS.spaceL)
            ], spacing: DS.spaceL) {
                QuickActionCard(
                    icon: "trash.fill",
                    title: "系统清理",
                    subtitle: "清理缓存、日志和临时文件",
                    gradient: DS.gradientPrimary,
                    action: { appState.selectedTab = .junkCleaner }
                )

                QuickActionCard(
                    icon: "app.badge.minus",
                    title: "应用卸载",
                    subtitle: "完全卸载应用及关联文件",
                    gradient: DS.gradientSuccess,
                    action: { appState.selectedTab = .appUninstaller }
                )

                QuickActionCard(
                    icon: "doc.on.doc",
                    title: "重复查找",
                    subtitle: "查找并清理重复文件",
                    gradient: DS.gradientWarm,
                    action: { appState.selectedTab = .duplicateFinder }
                )

                QuickActionCard(
                    icon: "chart.pie.fill",
                    title: "磁盘分析",
                    subtitle: "可视化磁盘空间使用",
                    gradient: DS.gradientCool,
                    action: { appState.selectedTab = .diskVisualizer }
                )
            }
        }
    }
}

// MARK: - 磁盘空间卡片

struct DiskSpaceCard: View {
    let diskUsage: DiskUsage
    @State private var animateProgress = false

    private var usageColor: Color {
        if diskUsage.usedPercentage > 0.9 { return DS.danger }
        if diskUsage.usedPercentage > 0.7 { return DS.warning }
        return DS.info
    }

    private var usageGradient: LinearGradient {
        if diskUsage.usedPercentage > 0.9 { return DS.gradientDanger }
        if diskUsage.usedPercentage > 0.7 { return DS.gradientWarm }
        return DS.gradientCool
    }

    var body: some View {
        VStack(spacing: DS.spaceXL) {
            // 头部
            HStack {
                HStack(spacing: DS.spaceS) {
                    Image(systemName: "internaldrive.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(DS.primary)

                    Text("磁盘空间")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(DS.textPrimary)
                }

                Spacer()

                Text(diskUsage.volumeName)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(DS.textSecondary)
                    .padding(.horizontal, DS.spaceM)
                    .padding(.vertical, DS.spaceXS)
                    .background(DS.bgTertiary)
                    .clipShape(Capsule())
            }

            // 圆形进度
            ZStack {
                // 背景圆环
                Circle()
                    .stroke(DS.bgTertiary, lineWidth: 12)

                // 进度圆环
                Circle()
                    .trim(from: 0, to: animateProgress ? diskUsage.usedPercentage : 0)
                    .stroke(
                        AngularGradient(
                            gradient: Gradient(colors: [
                                usageColor,
                                usageColor.opacity(0.6),
                                usageColor
                            ]),
                            center: .center,
                            startAngle: .degrees(0),
                            endAngle: .degrees(360 * diskUsage.usedPercentage)
                        ),
                        style: StrokeStyle(lineWidth: 12, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.spring(response: 1.2, dampingFraction: 0.8).delay(0.3), value: animateProgress)

                // 中心文字
                VStack(spacing: DS.spaceXS) {
                    Text("\(Int(diskUsage.usedPercentage * 100))%")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.textPrimary)

                    Text("已使用")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(DS.textSecondary)
                }
            }
            .frame(width: 160, height: 160)

            // 详细数据
            HStack(spacing: DS.spaceXL) {
                DiskStatItem(
                    label: "已使用",
                    value: FileSizeFormatter.string(fromBytes: diskUsage.usedBytes),
                    color: usageColor
                )

                Divider()
                    .frame(height: 40)

                DiskStatItem(
                    label: "可用",
                    value: FileSizeFormatter.string(fromBytes: diskUsage.availableBytes),
                    color: DS.success
                )

                Divider()
                    .frame(height: 40)

                DiskStatItem(
                    label: "总计",
                    value: FileSizeFormatter.string(fromBytes: diskUsage.totalBytes),
                    color: DS.textPrimary
                )
            }
        }
        .modernCard(padding: DS.spaceXXL)
        .onAppear {
            animateProgress = true
        }
    }
}

struct DiskStatItem: View {
    let label: String
    let value: String
    let color: Color

    var body: some View {
        VStack(spacing: DS.spaceXS) {
            Text(label)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(DS.textSecondary)

            Text(value)
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 快速操作卡片

struct QuickActionCard: View {
    let icon: String
    let title: String
    let subtitle: String
    let gradient: LinearGradient
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: DS.spaceL) {
                // 图标
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.2))
                        .frame(width: 48, height: 48)

                    Image(systemName: icon)
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(.white)
                }

                // 文字
                VStack(alignment: .leading, spacing: DS.spaceXS) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)

                    Text(subtitle)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                Spacer()

                // 箭头
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
                    .offset(x: isHovered ? 4 : 0)
            }
            .padding(DS.spaceL)
            .background(gradient)
            .clipShape(RoundedRectangle(cornerRadius: DS.radiusL))
            .shadow(
                color: DS.shadowMedium.color,
                radius: DS.shadowMedium.radius,
                x: DS.shadowMedium.x,
                y: DS.shadowMedium.y
            )
            .scaleEffect(isHovered ? 1.02 : 1.0)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.2)) {
                isHovered = hovering
            }
        }
    }
}

// MARK: - 系统信息卡片

struct SystemInfoCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: DS.spaceL) {
            Text("系统信息")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(DS.textPrimary)

            HStack(spacing: DS.spaceXL) {
                SystemInfoItem(
                    icon: "cpu",
                    label: "芯片",
                    value: chipInfo()
                )

                SystemInfoItem(
                    icon: "desktopcomputer",
                    label: "系统",
                    value: systemVersion()
                )

                SystemInfoItem(
                    icon: "memorychip",
                    label: "内存",
                    value: memoryInfo()
                )

                SystemInfoItem(
                    icon: "internaldrive",
                    label: "处理器",
                    value: "\(ProcessInfo.processInfo.activeProcessorCount) 核"
                )
            }
        }
        .modernCard(padding: DS.spaceXXL)
    }

    private func chipInfo() -> String {
        var size = 0
        sysctlbyname("machdep.cpu.brand_string", nil, &size, nil, 0)
        var machine = [CChar](repeating: 0, count: size)
        sysctlbyname("machdep.cpu.brand_string", &machine, &size, nil, 0)
        return String(cString: machine)
    }

    private func systemVersion() -> String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return "macOS \(version.majorVersion).\(version.minorVersion)"
    }

    private func memoryInfo() -> String {
        FileSizeFormatter.string(fromBytes: ProcessInfo.processInfo.physicalMemory)
    }
}

struct SystemInfoItem: View {
    let icon: String
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: DS.spaceS) {
            Image(systemName: icon)
                .font(.system(size: 24))
                .foregroundStyle(DS.primary)
                .frame(width: 48, height: 48)
                .background(DS.primary.opacity(0.1))
                .clipShape(Circle())

            VStack(spacing: DS.spaceXS) {
                Text(label)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(DS.textSecondary)

                Text(value)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(DS.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
