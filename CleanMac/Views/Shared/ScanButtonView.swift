import SwiftUI

/// 扫描按钮视图 - 专业美术级 UI
struct ScanButtonView: View {
    let isScanning: Bool
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: DS.spaceS) {
                if isScanning {
                    ProgressView()
                        .scaleEffect(0.8)
                        .tint(.white)
                } else {
                    Image(systemName: "sparkle.magnifyingglass")
                        .font(.system(size: 15, weight: .semibold))
                }

                Text(isScanning ? "扫描中..." : "开始扫描")
                    .font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, DS.spaceXL)
            .padding(.vertical, DS.spaceM)
            .background(isScanning ? AnyShapeStyle(DS.textTertiary) : AnyShapeStyle(DS.gradientPrimary))
            .clipShape(RoundedRectangle(cornerRadius: DS.radiusM))
            .shadow(
                color: isScanning ? .clear : DS.primary.opacity(0.3),
                radius: 8, x: 0, y: 4
            )
            .scaleEffect(isHovered ? 1.05 : 1.0)
            .animation(.easeInOut(duration: 0.2), value: isHovered)
        }
        .buttonStyle(.plain)
        .disabled(isScanning)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}
