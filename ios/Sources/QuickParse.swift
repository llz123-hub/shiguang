import Foundation

struct QuickResult {
    let title: String
    let due: Date
    let allDay: Bool
    let tag: String
}

/// 把一句话（如「明天下午三点开会」「五分钟后出门」）解析成标题 + 时间
enum QuickParse {

    private static let NUM = "(\\d+|[零〇一二两三四五六七八九十百]+)"

    /// 阿拉伯数字或中文数字转整数
    static func toInt(_ s: String) -> Int? {
        if s.isEmpty { return nil }
        if let n = Int(s) { return n }
        let digits: [Character: Int] = ["零": 0, "〇": 0, "一": 1, "二": 2, "两": 2, "三": 3,
                                        "四": 4, "五": 5, "六": 6, "七": 7, "八": 8, "九": 9]
        var total = 0
        var cur = 0
        for ch in s {
            if let d = digits[ch] {
                cur = d
            } else if ch == "十" {
                total += (cur == 0 ? 1 : cur) * 10
                cur = 0
            } else if ch == "百" {
                total += (cur == 0 ? 1 : cur) * 100
                cur = 0
            } else {
                return nil
            }
        }
        return total + cur
    }

    /// 在可变串里找第一个匹配；找到就把匹配段删掉，返回分组（0 为整段命中）
    private static func take(_ pattern: String, from mut: NSMutableString) -> [String]? {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return nil }
        let s = mut as String
        let ns = s as NSString
        guard let m = re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { return nil }
        var groups: [String] = []
        for i in 0..<m.numberOfRanges {
            let r = m.range(at: i)
            groups.append(r.location == NSNotFound ? "" : ns.substring(with: r))
        }
        mut.replaceCharacters(in: m.range, with: "")
        return groups
    }

    /// 解析口语。解析不出要做的事时返回 nil。
    static func parse(_ raw: String, now: Date = Date()) -> QuickResult? {
        var work = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if work.isEmpty { return nil }

        // 去掉开头的口头词
        let fillers = ["提醒我", "记得", "帮我", "我要", "我得", "我想", "我", "请", "麻烦", "别忘了", "记着"]
        var loop = true
        while loop {
            loop = false
            for f in fillers where work.hasPrefix(f) && work.count > f.count {
                work.removeFirst(f.count)
                loop = true
            }
        }

        let mut = NSMutableString(string: work)
        let cal = Calendar.current

        var relative: TimeInterval? = nil
        var dayOffset = 0
        var hasDayWord = false
        var period: String? = nil
        var weekdayTarget: Int? = nil
        var monthDay: (Int, Int)? = nil
        var hour: Int? = nil
        var minute = 0

        // 1) 相对时间：半小时后 / N小时后 / N分钟后 / N秒后 / N天后
        if take("半\\s*个?\\s*小时(?:后|以后|之后)", from: mut) != nil {
            relative = 1800
        } else if let g = take(NUM + "\\s*个?\\s*小时(?:后|以后|之后)", from: mut) {
            if let n = toInt(g[1]) { relative = TimeInterval(n * 3600) }
        } else if let g = take(NUM + "\\s*分钟(?:后|以后|之后)", from: mut) {
            if let n = toInt(g[1]) { relative = TimeInterval(n * 60) }
        } else if let g = take(NUM + "\\s*秒钟?(?:后|以后|之后)", from: mut) {
            if let n = toInt(g[1]) { relative = TimeInterval(n) }
        } else if let g = take(NUM + "\\s*天(?:后|以后|之后)", from: mut) {
            if let n = toInt(g[1]) {
                dayOffset += n
                hasDayWord = true
            }
        }

        // 2) 今天 / 明天 / 后天 / 今晚 / 明早 ...
        if let g = take("(大后天|后天|明天|明日|明晚|明早|今天|今日|今晚|今早)", from: mut) {
            hasDayWord = true
            let w = g[1]
            switch w {
            case "大后天": dayOffset += 3
            case "后天": dayOffset += 2
            case "明天", "明日", "明晚", "明早": dayOffset += 1
            default: break
            }
            if w.contains("晚") { period = "晚" }
            if w.contains("早") { period = "早" }
        }

        // 3) 周几
        if let g = take("(?:下个?|这个?)?(?:周|星期|礼拜)([一二三四五六日天1-7])", from: mut) {
            let map: [String: Int] = ["一": 2, "二": 3, "三": 4, "四": 5, "五": 6, "六": 7,
                                      "日": 1, "天": 1, "1": 2, "2": 3, "3": 4, "4": 5, "5": 6, "6": 7, "7": 1]
            weekdayTarget = map[g[1]]
        }

        // 4) 几月几号
        if let g = take("(\\d{1,2}|[一二三四五六七八九十]+)\\s*月\\s*(\\d{1,2}|[一二三四五六七八九十]+)\\s*[日号]", from: mut) {
            if let m = toInt(g[1]), let d = toInt(g[2]), m >= 1 && m <= 12 && d >= 1 && d <= 31 {
                monthDay = (m, d)
            }
        }

        // 5) 上午 / 下午 / 晚上 ...
        if period == nil, let g = take("(凌晨|早上|早晨|上午|中午|下午|傍晚|晚上|夜里|夜晚|晚)", from: mut) {
            period = g[1]
        }

        // 6) 几点：3点 / 三点半 / 3点20分 / 8:30
        if let g = take("(\\d{1,2}|[零〇一二两三四五六七八九十]+)\\s*[点时](?:\\s*(半|\\d{1,2}|[零〇一二两三四五六七八九十]+)\\s*分?)?", from: mut) {
            if let h = toInt(g[1]), h >= 0 && h <= 24 {
                hour = h
                if g[2] == "半" {
                    minute = 30
                } else if let mm = toInt(g[2]) {
                    minute = mm
                }
            }
        } else if let g = take("(\\d{1,2})[:：](\\d{2})", from: mut) {
            if let h = toInt(g[1]), let mm = toInt(g[2]), h >= 0 && h <= 23, mm >= 0 && mm <= 59 {
                hour = h
                minute = mm
            }
        }

        // 7) 算时间
        var due = now
        var allDay = false

        if let rel = relative {
            due = now.addingTimeInterval(rel)
            allDay = false
        } else {
            var base = cal.startOfDay(for: now)

            if let md = monthDay {
                var comps = cal.dateComponents([.year], from: now)
                comps.month = md.0
                comps.day = md.1
                comps.hour = 12
                comps.minute = 0
                comps.second = 0
                if let d = cal.date(from: comps) { base = cal.startOfDay(for: d) }
                hasDayWord = true
            } else if let wd = weekdayTarget {
                let today = cal.component(.weekday, from: now)
                var diff = wd - today
                if diff < 0 { diff += 7 }
                if let d = cal.date(byAdding: .day, value: diff, to: base) { base = d }
                hasDayWord = true
            } else if dayOffset != 0 {
                if let d = cal.date(byAdding: .day, value: dayOffset, to: base) { base = d }
            }

            var h = hour
            if h == nil, let p = period { h = defaultHour(p) }

            if let hh0 = h {
                var hh = hh0
                if hh == 24 { hh = 0 }
                if let p = period {
                    if p == "下午" || p == "晚上" || p == "晚" || p == "傍晚" || p == "夜里" || p == "夜晚" {
                        if hh < 12 { hh += 12 }
                    } else if p == "中午" {
                        if hh < 11 { hh += 12 }
                    } else if p == "凌晨" {
                        if hh == 12 { hh = 0 }
                    }
                }
                if let d = cal.date(bySettingHour: hh, minute: minute, second: 0, of: base) {
                    due = d
                }
                if due <= now {
                    due = cal.date(byAdding: .day, value: 1, to: due) ?? due
                }
                allDay = false
            } else {
                if let d = cal.date(bySettingHour: 9, minute: 0, second: 0, of: base) {
                    due = d
                }
                allDay = true
            }

            // 写了几月几号但今年已经过了 → 顺延到明年
            if monthDay != nil && due < cal.startOfDay(for: now) {
                due = cal.date(byAdding: .year, value: 1, to: due) ?? due
            }
            _ = hasDayWord
        }

        // 8) 剩下的就是标题
        var title = mut as String
        let trimSet = CharacterSet(charactersIn: " ，,。.、！!？?；;：:　的")
        title = title.trimmingCharacters(in: trimSet)
        while title.hasPrefix("去") && title.count > 1 {
            title.removeFirst(1)
        }
        while title.hasPrefix("的") && title.count > 1 {
            title.removeFirst(1)
        }
        title = title.trimmingCharacters(in: trimSet)
        if title.isEmpty { return nil }

        return QuickResult(title: title, due: due, allDay: allDay, tag: guessTag(title))
    }

    private static func defaultHour(_ period: String) -> Int {
        switch period {
        case "凌晨": return 6
        case "早上", "早晨", "早": return 8
        case "上午": return 9
        case "中午": return 12
        case "下午": return 14
        case "傍晚": return 18
        default: return 19   // 晚上 / 晚 / 夜里 / 夜晚
        }
    }

    static func guessTag(_ title: String) -> String {
        let work = ["开会", "会议", "报告", "汇报", "周报", "日报", "项目", "客户", "面试", "邮件",
                    "同事", "领导", "导师", "组会", "答辩", "开题", "交材料"]
        let study = ["论文", "文献", "实验", "作业", "考试", "复习", "背单词", "上课", "课程",
                     "看书", "读书", "学习", "写稿", "专利"]
        let life = ["买菜", "快递", "取件", "吃饭", "饭", "超市", "购物", "买", "缴费", "水电",
                    "房租", "洗衣", "打扫", "垃圾", "理发", "药", "医院", "跑步", "锻炼", "健身",
                    "洗澡", "睡觉", "起床"]
        for k in work where title.contains(k) { return "工作" }
        for k in study where title.contains(k) { return "学习" }
        for k in life where title.contains(k) { return "生活" }
        return "其他"
    }
}
