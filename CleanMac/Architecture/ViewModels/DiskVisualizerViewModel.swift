import Foundation

/// 视图模式
enum ViewMode: String, CaseIterable, Identifiable {
    case treemap
    case sunburst

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .treemap: return "矩形树图"
        case .sunburst: return "旭日图"
        }
    }
}

/// 磁盘可视化 ViewModel
@MainActor
@Observable
final class DiskVisualizerViewModel {
    var rootNode: DirectoryNode?
    var selectedNode: DirectoryNode?
    var viewMode: ViewMode = .treemap
    var isScanning = false
    var hasScanned = false
    var progress: ScanProgress = .idle
    var currentPath: [String] = []

    /// 开始扫描
    func startScan() async {
        isScanning = true
        hasScanned = false
        rootNode = nil
        selectedNode = nil

        let home = FileManager.default.homeDirectoryForCurrentUser
        currentPath = ["~"]

        progress = ScanProgress(
            phase: "正在分析磁盘空间...",
            filesScanned: 0,
            totalBytesFound: 0,
            fractionComplete: 0,
            currentDirectory: home.path
        )

        // 使用简化的串行计算器（更可靠）
        let calculator = DirectorySizeCalculator()
        let result = calculator.calculateSizesSync(root: home, maxDepth: 4)

        rootNode = result
        isScanning = false
        hasScanned = true

        progress = ScanProgress(
            phase: "分析完成",
            filesScanned: result.fileCount,
            totalBytesFound: result.totalSize,
            fractionComplete: 1.0,
            currentDirectory: ""
        )
    }

    /// 选择节点
    func selectNode(_ node: DirectoryNode) {
        selectedNode = node

        var path: [String] = []
        var current: DirectoryNode? = node
        while let n = current {
            path.insert(n.name, at: 0)
            current = n.parent
        }
        currentPath = path
    }

    /// 导航到面包屑位置
    func navigateToBreadcrumb(index: Int) {
        guard let root = rootNode else { return }

        if index == 0 {
            selectNode(root)
            return
        }

        var current = root
        for i in 1...index {
            if i < currentPath.count {
                if let child = current.children.first(where: { $0.name == currentPath[i] }) {
                    current = child
                }
            }
        }
        selectNode(current)
    }
}

/// 目录节点
class DirectoryNode: Identifiable {
    let id = UUID()
    let url: URL
    let name: String
    var totalSize: UInt64 = 0
    var ownSize: UInt64 = 0
    var children: [DirectoryNode] = []
    var fileCount: Int = 0
    var fileTypes: [String: UInt64] = [:]
    var depth: Int = 0
    var percentageOfParent: Double = 0
    weak var parent: DirectoryNode?

    init(url: URL, name: String? = nil) {
        self.url = url
        self.name = name ?? url.lastPathComponent
    }

    var sortedChildren: [DirectoryNode] {
        children.sorted { $0.totalSize > $1.totalSize }
    }

    func calculatePercentages() {
        guard totalSize > 0 else { return }
        for child in children {
            child.percentageOfParent = Double(child.totalSize) / Double(totalSize)
            child.calculatePercentages()
        }
    }
}

/// 目录大小计算器（简化可靠版本）
struct DirectorySizeCalculator {
    private let keys: Set<URLResourceKey> = [.isDirectoryKey, .fileSizeKey, .isSymbolicLinkKey]

    /// 同步计算目录大小（更可靠）
    func calculateSizesSync(root: URL, maxDepth: Int) -> DirectoryNode {
        let rootNode = DirectoryNode(url: root)
        rootNode.depth = 0

        calculateNode(node: rootNode, maxDepth: maxDepth, currentDepth: 0)
        rootNode.calculatePercentages()

        return rootNode
    }

    private func calculateNode(node: DirectoryNode, maxDepth: Int, currentDepth: Int) {
        guard currentDepth < maxDepth else { return }

        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: node.url,
            includingPropertiesForKeys: Array(keys),
            options: .skipsHiddenFiles
        ) else { return }

        for item in contents {
            guard let resourceValues = try? item.resourceValues(forKeys: keys) else { continue }
            if resourceValues.isSymbolicLink == true { continue }

            if resourceValues.isDirectory == true {
                // 创建子目录节点
                let childNode = DirectoryNode(url: item)
                childNode.depth = currentDepth + 1
                childNode.parent = node

                // 递归计算子目录
                calculateNode(node: childNode, maxDepth: maxDepth, currentDepth: currentDepth + 1)

                // 只添加有内容的子目录
                if childNode.totalSize > 0 {
                    node.children.append(childNode)
                    node.totalSize += childNode.totalSize
                    node.fileCount += childNode.fileCount

                    // 合并文件类型统计
                    for (ext, size) in childNode.fileTypes {
                        node.fileTypes[ext, default: 0] += size
                    }
                }
            } else {
                // 处理文件
                let fileSize = UInt64(resourceValues.fileSize ?? 0)
                node.ownSize += fileSize
                node.totalSize += fileSize
                node.fileCount += 1

                let ext = item.pathExtension.lowercased()
                if !ext.isEmpty {
                    node.fileTypes[ext, default: 0] += fileSize
                }
            }
        }
    }
}
