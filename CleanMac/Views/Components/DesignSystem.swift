import SwiftUI

// MARK: - 设计系统
//
// 色彩灵感：macOS Sonoma 的柔和渐变 + 专业工具软件的克制用色
// 暗色模式：中性色与背景色自动适配 Light/Dark Mode
// 字体层级：遵循 Apple HIG 的 Type Scale
// 圆角系统：8 / 12 / 16 / 20 四级圆角
// 间距系统：4 / 8 / 12 / 16 / 24 / 32 / 48 八级间距

/// 设计系统色彩
enum DS {
    // MARK: - 品牌色
    static let primary = Color(hex: "5E6AD2")       // 靛蓝 - 主色调
    static let primaryLight = Color(hex: "8B92E8")  // 浅靛蓝
    static let primaryDark = Color(hex: "424BA0")   // 深靛蓝

    // MARK: - 功能色
    static let success = Color(hex: "4CAF50")       // 成功绿
    static let warning = Color(hex: "FF9800")       // 警告橙
    static let danger = Color(hex: "F44336")        // 危险红
    static let info = Color(hex: "2196F3")          // 信息蓝

    // MARK: - 中性色（支持暗色模式）
    static let textPrimary = Color(nsColor: .labelColor)
    static let textSecondary = Color(nsColor: .secondaryLabelColor)
    static let textTertiary = Color(nsColor: .tertiaryLabelColor)

    // MARK: - 背景色（支持暗色模式）
    static let bgPrimary = Color(nsColor: .windowBackgroundColor)
    static let bgSecondary = Color(nsColor: .underPageBackgroundColor)
    static let bgTertiary = Color(nsColor: .controlBackgroundColor)

    // MARK: - 渐变色
    static let gradientPrimary = LinearGradient(
        colors: [Color(hex: "5E6AD2"), Color(hex: "8B92E8")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let gradientSuccess = LinearGradient(
        colors: [Color(hex: "4CAF50"), Color(hex: "81C784")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let gradientDanger = LinearGradient(
        colors: [Color(hex: "F44336"), Color(hex: "EF9A9A")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let gradientWarm = LinearGradient(
        colors: [Color(hex: "FF9800"), Color(hex: "FFB74D")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let gradientCool = LinearGradient(
        colors: [Color(hex: "2196F3"), Color(hex: "64B5F6")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // MARK: - 圆角
    static let radiusS: CGFloat = 8
    static let radiusM: CGFloat = 12
    static let radiusL: CGFloat = 16
    static let radiusXL: CGFloat = 20

    // MARK: - 间距
    static let spaceXS: CGFloat = 4
    static let spaceS: CGFloat = 8
    static let spaceM: CGFloat = 12
    static let spaceL: CGFloat = 16
    static let spaceXL: CGFloat = 24
    static let spaceXXL: CGFloat = 32
    static let spaceXXXL: CGFloat = 48

    // MARK: - 字体层级
    static let fontLargeTitle = Font.system(size: 36, weight: .bold, design: .rounded)
    static let fontTitle = Font.system(size: 28, weight: .bold, design: .rounded)
    static let fontTitle2 = Font.system(size: 22, weight: .semibold, design: .rounded)
    static let fontTitle3 = Font.system(size: 20, weight: .semibold)
    static let fontHeadline = Font.system(size: 16, weight: .semibold)
    static let fontBody = Font.system(size: 15, weight: .medium)
    static let fontCallout = Font.system(size: 14, weight: .medium)
    static let fontCaption = Font.system(size: 13, weight: .medium)
    static let fontCaption2 = Font.system(size: 12, weight: .medium)
    static let fontCaption3 = Font.system(size: 11, weight: .medium)

    // MARK: - 动画预设
    static let animationQuick = Animation.easeInOut(duration: 0.2)
    static let animationNormal = Animation.easeInOut(duration: 0.3)
    static let animationSpring = Animation.spring(response: 0.5, dampingFraction: 0.8)
    static let animationSpringSlow = Animation.spring(response: 1.2, dampingFraction: 0.8)

    // MARK: - 阴影
    static let shadowSmall = ShadowStyle(
        color: .black.opacity(0.05),
        radius: 4,
        x: 0, y: 2
    )

    static let shadowMedium = ShadowStyle(
        color: .black.opacity(0.08),
        radius: 8,
        x: 0, y: 4
    )

    static let shadowLarge = ShadowStyle(
        color: .black.opacity(0.12),
        radius: 16,
        x: 0, y: 8
    )
}

struct ShadowStyle {
    let color: Color
    let radius: CGFloat
    let x: CGFloat
    let y: CGFloat
}

// MARK: - Color Hex 扩展

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// MARK: - 修饰符扩展

extension View {
    /// 现代卡片样式
    func modernCard(padding: CGFloat = DS.spaceL) -> some View {
        self
            .padding(padding)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: DS.radiusL))
            .shadow(
                color: DS.shadowSmall.color,
                radius: DS.shadowSmall.radius,
                x: DS.shadowSmall.x,
                y: DS.shadowSmall.y
            )
    }

    /// 玻璃态背景
    func glassBackground(cornerRadius: CGFloat = DS.radiusL) -> some View {
        self
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(.white.opacity(0.2), lineWidth: 1)
            )
    }

    /// 悬停效果
    func hoverEffect() -> some View {
        self.modifier(HoverEffectModifier())
    }

    /// 渐入动画
    func fadeIn(delay: Double = 0) -> some View {
        self.modifier(FadeInModifier(delay: delay))
    }

    /// 滑入动画
    func slideIn(from: Edge = .bottom, delay: Double = 0) -> some View {
        self.modifier(SlideInModifier(from: from, delay: delay))
    }
}

// MARK: - 动画修饰符

struct HoverEffectModifier: ViewModifier {
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(isHovered ? 1.02 : 1.0)
            .shadow(
                color: isHovered ? .black.opacity(0.1) : .clear,
                radius: isHovered ? 8 : 0,
                x: 0, y: isHovered ? 4 : 0
            )
            .animation(.easeInOut(duration: 0.2), value: isHovered)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

struct FadeInModifier: ViewModifier {
    let delay: Double
    @State private var opacity: Double = 0

    func body(content: Content) -> some View {
        content
            .opacity(opacity)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.5).delay(delay)) {
                    opacity = 1
                }
            }
    }
}

struct SlideInModifier: ViewModifier {
    let from: Edge
    let delay: Double
    @State private var offset: CGFloat = 20

    func body(content: Content) -> some View {
        content
            .offset(y: offset)
            .opacity(offset == 0 ? 1 : 0)
            .onAppear {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.8).delay(delay)) {
                    offset = 0
                }
            }
    }
}
