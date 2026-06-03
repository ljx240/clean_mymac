import Foundation

/// 重复文件组
struct DuplicateGroup: Identifiable, Sendable {
    let id: UUID
    let fileHash: String
    let fileSize: UInt64
    let totalWastedSpace: UInt64
    var files: [DuplicateFile]
    var recommendedKeepIndex: Int?

    init(id: UUID = UUID(), fileHash: String, fileSize: UInt64, files: [DuplicateFile]) {
        self.id = id
        self.fileHash = fileHash
        self.fileSize = fileSize
        self.files = files
        self.totalWastedSpace = UInt64(files.count - 1) * fileSize
        self.recommendedKeepIndex = Self.findRecommendedKeep(files: files)
    }

    /// 启发式推荐保留：最新的文件，或在最重要位置的文件
    private static func findRecommendedKeep(files: [DuplicateFile]) -> Int? {
        guard !files.isEmpty else { return nil }
        // 优先保留最新的文件
        return files.enumerated().max(by: { $0.element.lastModified < $1.element.lastModified })?.offset
    }
}

/// 重复文件
struct DuplicateFile: Identifiable, Sendable {
    let id: UUID
    let path: URL
    let sizeInBytes: UInt64
    let lastModified: Date
    let creationDate: Date?
    var isMarkedForDeletion: Bool

    init(id: UUID = UUID(), path: URL, sizeInBytes: UInt64, lastModified: Date, creationDate: Date? = nil, isMarkedForDeletion: Bool = false) {
        self.id = id
        self.path = path
        self.sizeInBytes = sizeInBytes
        self.lastModified = lastModified
        self.creationDate = creationDate
        self.isMarkedForDeletion = isMarkedForDeletion
    }
}
