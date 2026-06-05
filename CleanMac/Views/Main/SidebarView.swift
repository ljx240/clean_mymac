import SwiftUI

/// 侧边栏导航视图 - 专业美术级 UI
struct SidebarView: View {
    @Binding var selection: AppTab

    var body: some View {
        List(selection: $selection) {
            // MARK: - 概览区
            Section {
                sidebarItem(.dashboard)
            } header: {
                Text("概览")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DS.textTertiary)
                    .textCase(.uppercase)
                    .tracking(0.5)
            }

            // MARK: - 清理工具区
            Section {
                sidebarItem(.junkCleaner)
                sidebarItem(.appUninstaller)
                sidebarItem(.duplicateFinder)
            } header: {
                Text("清理工具")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DS.textTertiary)
                    .textCase(.uppercase)
                    .tracking(0.5)
            }

            // MARK: - 开发者工具区
            Section {
                sidebarItem(.dockerCleaner)
            } header: {
                Text("开发者工具")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DS.textTertiary)
                    .textCase(.uppercase)
                    .tracking(0.5)
            }

            // MARK: - 分析区
            Section {
                sidebarItem(.diskVisualizer)
            } header: {
                Text("分析")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DS.textTertiary)
                    .textCase(.uppercase)
                    .tracking(0.5)
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("")
        .safeAreaInset(edge: .top) {
            // 自定义标题区
            VStack(spacing: DS.spaceS) {
                HStack(spacing: DS.spaceS) {
                    // Logo
                    ZStack {
                        Circle()
                            .fill(DS.gradientPrimary)
                            .frame(width: 32, height: 32)

                        Image(systemName: "sparkles")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                    }

                    Text("CleanMac")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.textPrimary)

                    Spacer()
                }
                .padding(.horizontal, DS.spaceL)
                .padding(.top, DS.spaceS)
            }
            .padding(.bottom, DS.spaceS)
        }
    }

    private func sidebarItem(_ tab: AppTab) -> some View {
        Label {
            Text(tab.displayName)
                .font(.system(size: 14, weight: .medium))
        } icon: {
            ZStack {
                RoundedRectangle(cornerRadius: DS.radiusS)
                    .fill(selection == tab ? DS.primary.opacity(0.15) : .clear)
                    .frame(width: 28, height: 28)

                Image(systemName: tab.icon)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(selection == tab ? DS.primary : DS.textSecondary)
            }
        }
        .tag(tab)
    }
}
