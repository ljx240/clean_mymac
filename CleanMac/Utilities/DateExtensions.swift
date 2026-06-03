import Foundation

extension Date {
    /// 是否在指定天数之前
    func isOlderThan(days: Int) -> Bool {
        guard let threshold = Calendar.current.date(byAdding: .day, value: -days, to: Date()) else {
            return false
        }
        return self < threshold
    }

    /// 是否在指定小时前
    func isOlderThan(hours: Int) -> Bool {
        guard let threshold = Calendar.current.date(byAdding: .hour, value: -hours, to: Date()) else {
            return false
        }
        return self < threshold
    }

    /// 相对时间描述
    var relativeDescription: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        formatter.locale = Locale(identifier: "zh_CN")
        return formatter.localizedString(for: self, relativeTo: Date())
    }

    /// 短日期格式
    var shortDescription: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.locale = Locale(identifier: "zh_CN")
        return formatter.string(from: self)
    }
}
