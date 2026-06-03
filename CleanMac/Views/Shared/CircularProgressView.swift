import SwiftUI

/// 圆形进度指示器 - 专业美术级 UI
struct CircularProgressView: View {
    let progress: Double
    let lineWidth: CGFloat
    let size: CGFloat
    let showPercentage: Bool
    let gradient: LinearGradient

    init(
        progress: Double,
        lineWidth: CGFloat = 10,
        size: CGFloat = 80,
        showPercentage: Bool = true,
        gradient: LinearGradient = DS.gradientPrimary
    ) {
        self.progress = progress
        self.lineWidth = lineWidth
        self.size = size
        self.showPercentage = showPercentage
        self.gradient = gradient
    }

    var body: some View {
        ZStack {
            // 背景圆环
            Circle()
                .stroke(DS.bgTertiary, lineWidth: lineWidth)

            // 进度圆环
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [
                            DS.primary,
                            DS.primaryLight,
                            DS.primary
                        ]),
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(360 * progress)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.8, dampingFraction: 0.7), value: progress)

            // 百分比文字
            if showPercentage {
                VStack(spacing: 2) {
                    Text("\(Int(progress * 100))%")
                        .font(.system(size: size * 0.22, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.textPrimary)
                }
            }
        }
        .frame(width: size, height: size)
    }
}
