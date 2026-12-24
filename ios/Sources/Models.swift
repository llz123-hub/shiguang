import Foundation

/// 重复规则
enum RepeatRule: String, Codable, CaseIterable, Identifiable {
    case none
    case daily
    case weekday
    case weekly
    case monthly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return "不重复"
        case .daily: return "每天"
        case .weekday: return "工作日"
        case .weekly: return "每周"
        case .monthly: return "每月"
        }
    }
}

/// 一条待办
struct Todo: Identifiable, Codable, Equatable {
    var id: String = UUID().uuidString
    var title: String
    var note: String = ""
    var due: Date? = nil
    var allDay: Bool = false
    var repeatRule: RepeatRule = .none
    var important: Bool = false
    var tag: String = "其他"
    var done: Bool = false
    /// 提前多少分钟提醒，0 表示准时。可多选。
    var leads: [Int] = [0]
    var createdAt: Date = Date()
}

/// 日期文字工具
enum Fmt {
    static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日"
        return f
    }()

    static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "HH:mm"
        return f
    }()

    static let weekdayNames = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]

    static func weekday(from date: Date) -> String {
        let wd = Calendar.current.component(.weekday, from: date)
        return weekdayNames[max(0, min(6, wd - 1))]
    }

    /// 今天 / 明天 / 昨天 / M月d日
    static func dayLabel(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return "今天" }
        if cal.isDateInTomorrow(date) { return "明天" }
        if cal.isDateInYesterday(date) { return "昨天" }
        return dayFormatter.string(from: date)
    }

    /// 到期时间文案
    static func dueText(_ todo: Todo) -> String {
        guard let d = todo.due else { return "没有设置时间" }
        let day = dayLabel(d) + " " + weekday(from: d)
        if todo.allDay { return day + " · 全天" }
        return day + " " + timeFormatter.string(from: d)
    }

    /// 提前量文案
    static func leadText(_ lead: Int) -> String {
        if lead <= 0 { return "准时" }
        if lead % 1440 == 0 { return "提前 \(lead / 1440) 天" }
        if lead % 60 == 0 { return "提前 \(lead / 60) 小时" }
        return "提前 \(lead) 分"
    }
}

/// 重复规则的下一次时间
enum Repeats {
    static func nextOccurrence(after due: Date, rule: RepeatRule) -> Date? {
        let cal = Calendar.current
        switch rule {
        case .none:
            return nil
        case .daily:
            return cal.date(byAdding: .day, value: 1, to: due)
        case .weekly:
            return cal.date(byAdding: .weekOfYear, value: 1, to: due)
        case .monthly:
            return cal.date(byAdding: .month, value: 1, to: due)
        case .weekday:
            var d = due
            for _ in 0..<8 {
                guard let n = cal.date(byAdding: .day, value: 1, to: d) else { return nil }
                d = n
                let wd = cal.component(.weekday, from: d) // 1 = 周日, 7 = 周六
                if wd >= 2 && wd <= 6 { return d }
            }
            return nil
        }
    }
}
