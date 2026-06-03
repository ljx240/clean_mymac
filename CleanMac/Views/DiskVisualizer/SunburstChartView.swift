import SwiftUI
import AppKit

/// Sunburst 旭日图视图 - 使用 SwiftUI Canvas 渲染
struct SunburstChartView: View {
    let node: DirectoryNode?
    let size: CGSize
    let onNodeSelected: (DirectoryNode) -> Void

    @State private var arcs: [SunburstArc] = []
    @State private var hoveredArc: SunburstArc?

    private var center: CGPoint {
        CGPoint(x: size.width / 2, y: size.height / 2)
    }

    private var maxRadius: CGFloat {
        min(size.width, size.height) / 2 - 20
    }

    var body: some View {
        Canvas { context, canvasSize in
            // 绘制所有弧形
            for arc in arcs {
                let path = createArcPath(arc: arc)

                // 填充颜色
                context.fill(path, with: .color(arc.color))

                // 边框
                context.stroke(
                    path,
                    with: .color(.white.opacity(0.3)),
                    lineWidth: 1
                )

                // 高亮悬停项
                if arc.id == hoveredArc?.id {
                    context.fill(path, with: .color(.white.opacity(0.2)))
                }

                // 绘制文字（如果弧形足够大）
                let angleSpan = arc.endAngle - arc.startAngle
                let radius = (arc.innerRadius + arc.outerRadius) / 2
                let arcLength = angleSpan * radius

                if arcLength > 50 {
                    let midAngle = (arc.startAngle + arc.endAngle) / 2
                    let textX = center.x + radius * cos(midAngle)
                    let textY = center.y + radius * sin(midAngle)

                    let text = Text(arc.node.name)
                        .font(.system(size: min(10, arcLength / 6), weight: .medium))
                        .foregroundColor(.white)
                    context.draw(text, at: CGPoint(x: textX, y: textY))
                }
            }

            // 绘制中心圆
            let centerPath = Path(ellipseIn: CGRect(
                x: center.x - 30,
                y: center.y - 30,
                width: 60,
                height: 60
            ))
            context.fill(centerPath, with: .color(DS.bgPrimary))

            // 中心文字
            let centerText = Text("~")
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(DS.textPrimary)
            context.draw(centerText, at: center)
        }
        .frame(width: size.width, height: size.height)
        .onHover { hovering in
            if !hovering {
                hoveredArc = nil
            }
        }
        .onContinuousHover { phase in
            switch phase {
            case .active(let location):
                hoveredArc = findArc(at: location)
            case .ended:
                hoveredArc = nil
            }
        }
        .onTapGesture { location in
            if let arc = findArc(at: location) {
                onNodeSelected(arc.node)
            }
        }
        .onChange(of: node?.id) {
            updateArcs()
        }
        .onChange(of: size) {
            updateArcs()
        }
        .onAppear {
            updateArcs()
        }
    }

    private func createArcPath(arc: SunburstArc) -> Path {
        var path = Path()
        path.addArc(
            center: center,
            radius: (arc.innerRadius + arc.outerRadius) / 2,
            startAngle: .radians(Double(arc.startAngle)),
            endAngle: .radians(Double(arc.endAngle)),
            clockwise: false
        )
        return path.strokedPath(StrokeStyle(
            lineWidth: arc.outerRadius - arc.innerRadius,
            lineCap: .butt
        ))
    }

    private func findArc(at point: CGPoint) -> SunburstArc? {
        let dx = point.x - center.x
        let dy = point.y - center.y
        let distance = sqrt(dx * dx + dy * dy)
        var angle = atan2(dy, dx)

        // 转换到 0...2π 范围
        if angle < 0 {
            angle += 2 * .pi
        }

        return arcs.first { arc in
            distance >= arc.innerRadius &&
            distance <= arc.outerRadius &&
            angle >= arc.startAngle &&
            angle <= arc.endAngle
        }
    }

    private func updateArcs() {
        guard let node = node, size.width > 10, size.height > 10 else {
            arcs = []
            return
        }

        let layout = SunburstLayout()
        arcs = layout.calculate(node: node, center: center, maxRadius: maxRadius)
    }
}

/// Sunburst 弧形
struct SunburstArc: Identifiable {
    let id: UUID
    let node: DirectoryNode
    let innerRadius: CGFloat
    let outerRadius: CGFloat
    let startAngle: CGFloat
    let endAngle: CGFloat
    let color: Color
}

/// Sunburst 布局算法
class SunburstLayout {
    private var arcs: [SunburstArc] = []

    func calculate(node: DirectoryNode, center: CGPoint, maxRadius: CGFloat) -> [SunburstArc] {
        arcs = []
        let ringWidth = maxRadius / 5  // 最多 5 层
        layoutNode(node, startAngle: 0, endAngle: 2 * .pi, ringIndex: 0, ringWidth: ringWidth)
        return arcs
    }

    private func layoutNode(
        _ node: DirectoryNode,
        startAngle: CGFloat,
        endAngle: CGFloat,
        ringIndex: Int,
        ringWidth: CGFloat
    ) {
        guard node.totalSize > 0 else { return }

        let innerRadius = CGFloat(ringIndex) * ringWidth + 30  // 30 是中心圆半径
        let outerRadius = innerRadius + ringWidth

        // 为子节点分配弧形
        let children = node.sortedChildren
        guard !children.isEmpty else { return }

        let totalSize = children.reduce(0) { $0 + $1.totalSize }
        var currentAngle = startAngle

        for child in children {
            let ratio = Double(child.totalSize) / Double(totalSize)
            let angleSpan = (endAngle - startAngle) * CGFloat(ratio)

            if angleSpan > 0.02 {  // 最小角度阈值
                let color = DirectoryNode.colorForFileType(child.fileTypes, depth: ringIndex)

                arcs.append(SunburstArc(
                    id: child.id,
                    node: child,
                    innerRadius: innerRadius,
                    outerRadius: outerRadius,
                    startAngle: currentAngle,
                    endAngle: currentAngle + angleSpan,
                    color: color
                ))

                // 递归处理子节点
                if !child.children.isEmpty {
                    layoutNode(
                        child,
                        startAngle: currentAngle,
                        endAngle: currentAngle + angleSpan,
                        ringIndex: ringIndex + 1,
                        ringWidth: ringWidth
                    )
                }
            }

            currentAngle += angleSpan
        }
    }
}
