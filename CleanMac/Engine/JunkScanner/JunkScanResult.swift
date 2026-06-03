import Foundation

/// 垃圾扫描结果
struct JunkScanResult: ScanResultItem {
    let id: UUID
    let category: JunkCategory
    let displayName: String
    let filePath: URL
    let sizeInBytes: UInt64
    let lastModified: Date?
    let associatedAppName: String?
    let safetyLevel: SafetyLevel
    var isSelected: Bool

    init(
        id: UUID = UUID(),
        category: JunkCategory,
        displayName: String,
        filePath: URL,
        sizeInBytes: UInt64,
        lastModified: Date? = nil,
        associatedAppName: String? = nil,
        safetyLevel: SafetyLevel = .safe,
        isSelected: Bool = false
    ) {
        self.id = id
        self.category = category
        self.displayName = displayName
        self.filePath = filePath
        self.sizeInBytes = sizeInBytes
        self.lastModified = lastModified
        self.associatedAppName = associatedAppName
        self.safetyLevel = safetyLevel
        self.isSelected = isSelected
    }
}
