import SwiftUI
import AppKit

/// Treemap 矩形树图视图 - 使用 SwiftUI Canvas 渲染
struct TreemapChartView: View {
    let node: DirectoryNode?
    let size: CGSize
    let onNodeSelected: (DirectoryNode) -> Void

    @State private var rects: [TreemapRect] = []
    @State private var hoveredRect: TreemapRect?

    var body: some View {
        Canvas { context, canvasSize in
            // 绘制所有矩形
            for rect in rects {
                let cgRect = rect.rect

                // 填充颜色
                context.fill(Path(cgRect), with: .color(rect.color))

                // 边框
                context.stroke(
                    Path(cgRect),
                    with: .color(.white.opacity(0.3)),
                    lineWidth: 1
                )

                // 高亮悬停项
                if rect.id == hoveredRect?.id {
                    context.fill(Path(cgRect), with: .color(.white.opacity(0.2)))
                }

                // 绘制文字（如果矩形足够大）
                if cgRect.width > 60 && cgRect.height > 30 {
                    let textRect = cgRect.insetBy(dx: 6, dy: 4)

                    // 文件名
                    let nameText = Text(rect.node.name)
                        .font(.system(size: min(12, cgRect.height / 4), weight: .medium))
                        .foregroundColor(.white)
                    context.draw(
                        nameText,
                        at: CGPoint(x: textRect.minX, y: textRect.minY + 10),
                        anchor: .topLeading
                    )

                    // 大小
                    if cgRect.height > 45 {
                        let sizeText = Text(FileSizeFormatter.shortString(fromBytes: rect.node.totalSize))
                            .font(.system(size: min(10, cgRect.height / 5), weight: .regular, design: .monospaced))
                            .foregroundColor(.white.opacity(0.8))
                        context.draw(
                            sizeText,
                            at: CGPoint(x: textRect.minX, y: textRect.maxY - 8),
                            anchor: .bottomLeading
                        )
                    }
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .onHover { hovering in
            if !hovering {
                hoveredRect = nil
            }
        }
        .onContinuousHover { phase in
            switch phase {
            case .active(let location):
                hoveredRect = rects.first { $0.rect.contains(location) }
            case .ended:
                hoveredRect = nil
            }
        }
        .onTapGesture { location in
            if let rect = rects.first(where: { $0.rect.contains(location) }) {
                onNodeSelected(rect.node)
            }
        }
        .onChange(of: node?.id) {
            updateRects()
        }
        .onChange(of: size) {
            updateRects()
        }
        .onAppear {
            updateRects()
        }
    }

    private func updateRects() {
        guard let node = node, size.width > 10, size.height > 10 else {
            rects = []
            return
        }

        let layout = TreemapLayout()
        rects = layout.calculate(node: node, rect: CGRect(origin: .zero, size: size))
    }
}

/// Treemap 矩形
struct TreemapRect: Identifiable {
    let id: UUID
    let node: DirectoryNode
    let rect: CGRect
    let color: Color
}

/// Squarified Treemap 布局算法
class TreemapLayout {
    private var rects: [TreemapRect] = []

    func calculate(node: DirectoryNode, rect: CGRect) -> [TreemapRect] {
        rects = []
        squarify(node: node, rect: rect, depth: 0)
        return rects
    }

    private func squarify(node: DirectoryNode, rect: CGRect, depth: Int) {
        guard node.totalSize > 0 else { return }

        // 过滤掉太小的子节点
        let minSize = node.totalSize / 500  // 0.2% 阈值
        let children = node.sortedChildren.filter { $0.totalSize > minSize }

        guard !children.isEmpty else { return }

        // 为子节点分配矩形
        let totalSize = children.reduce(0) { $0 + $1.totalSize }
        var remainingRect = rect

        for child in children {
            let ratio = Double(child.totalSize) / Double(totalSize)
            let (childRect, newRemaining) = splitRect(remainingRect, ratio: ratio)

            if childRect.width > 5 && childRect.height > 5 {
                let color = DirectoryNode.colorForFileType(child.fileTypes, depth: depth)
                rects.append(TreemapRect(id: child.id, node: child, rect: childRect, color: color))

                // 递归处理子节点
                if !child.children.isEmpty {
                    squarify(node: child, rect: childRect, depth: depth + 1)
                }
            }

            remainingRect = newRemaining
        }
    }

    private func splitRect(_ rect: CGRect, ratio: Double) -> (CGRect, CGRect) {
        let isWide = rect.width > rect.height

        if isWide {
            let splitWidth = rect.width * CGFloat(ratio)
            let childRect = CGRect(x: rect.minX, y: rect.minY, width: splitWidth, height: rect.height)
            let remaining = CGRect(x: rect.minX + splitWidth, y: rect.minY, width: rect.width - splitWidth, height: rect.height)
            return (childRect, remaining)
        } else {
            let splitHeight = rect.height * CGFloat(ratio)
            let childRect = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: splitHeight)
            let remaining = CGRect(x: rect.minX, y: rect.minY + splitHeight, width: rect.width, height: rect.height - splitHeight)
            return (childRect, remaining)
        }
    }
}
