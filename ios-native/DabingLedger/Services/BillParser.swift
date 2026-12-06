import Foundation

/// 支付 App 账单列表截图的本地解析。输入是 OCR 拼好的行，不联网。
enum BillParser {
    enum Source: String {
        case paypay, alipay, wechat
        var currency: String { self == .paypay ? "JPY" : "CNY" }
        var paymentMethod: String {
            switch self {
            case .paypay: "PayPay"
            case .alipay: "支付宝"
            case .wechat: "微信"
            }
        }
    }

    struct Entry {
        var source: Source
        var name: String
        /// 原币金额，总是正数
        var amount: Double
        var isIncome: Bool
        var date: Date
        var category: String
    }

    static func detect(_ rows: [String]) -> Source? {
        let text = rows.joined(separator: "\n").precomposedStringWithCompatibilityMapping.filter { $0 != " " }
        if text.contains("取引履歴") || text.contains("PayPay残高") { return .paypay }
        if text.contains("搜索交易记录") || text.contains("收支分析") { return .alipay }
        if text.contains("查找交易") || text.contains("收支统计") { return .wechat }
        return nil
    }

    /// 每张截图一组行。认不出来源的截图返回 nil。
    /// 重叠截图里的同一笔（时间、金额、收支方向相同）只留一次。
    static func parse(_ shots: [[String]], now: Date = Date()) -> [Entry]? {
        var all: [Entry] = []
        var refunded: [Double] = []
        var seen: [String: Int] = [:]
        for rows in shots {
            guard let source = detect(rows) else { return nil }
            let shot = read(rows, source: source, now: now)
            refunded += shot.refunded
            var here: [String: Int] = [:]
            for entry in shot.entries {
                let key = "\(source.rawValue)|\(Int(entry.date.timeIntervalSince1970))|\(Int((entry.amount * 100).rounded()))|\(entry.isIncome)"
                here[key, default: 0] += 1
                // 同一张图里两笔一模一样的是真的两笔。
                if here[key]! > seen[key, default: 0] { all.append(entry) }
            }
            seen.merge(here) { max($0, $1) }
        }
        // 全额退款的支出已经去掉了，对应的退款收入也去掉。
        for amount in refunded {
            if let i = all.firstIndex(where: { $0.isIncome && $0.amount == amount && $0.name.contains("退款") }) { all.remove(at: i) }
        }
        return all.sorted { $0.date > $1.date }
    }

    private struct Pending {
        var name: String
        var amount: Double
        var isIncome: Bool
        var date: Date?
        var category: String?
        var refunded = false
    }

    private static func read(_ rows: [String], source: Source, now: Date) -> (entries: [Entry], refunded: [Double]) {
        var entries: [Entry] = []
        var refunded: [Double] = []
        var pending: Pending?
        var year: Int?

        // 没认到时间的记录（只露出一半的）直接丢掉。
        func flush() {
            defer { pending = nil }
            guard let p = pending, let date = p.date, p.amount > 0 else { return }
            if p.refunded && !p.isIncome { return refunded.append(p.amount) }
            // 充值和提现是自己的钱在挪动。
            if ["チャージ", "零钱提现", "零钱充值"].contains(where: p.name.contains) { return }
            entries.append(Entry(
                source: source, name: p.name, amount: p.amount, isIncome: p.isIncome, date: date,
                category: p.category ?? category(of: p.name)))
        }

        for raw in rows {
            let row = raw.precomposedStringWithCompatibilityMapping.trimmingCharacters(in: .whitespaces)
            if source == .wechat, let m = row.firstMatch(of: /(20\d{2})年\s*(\d{1,2})月/), !row.contains("日") {
                year = Int(m.1)
                continue
            }
            if let title = title(row, source: source) {
                flush()
                pending = title
                continue
            }
            // PayPay 的积分行：下面的日期属于积分，不属于上一笔。
            if source == .paypay, row.wholeMatch(of: /.*\d\s*pt/) != nil {
                flush()
                continue
            }
            if pending == nil { continue }
            if row.contains("已全额退款") { pending!.refunded = true }
            if source == .alipay, let c = alipayCategories[row] { pending!.category = c }
            if pending!.date == nil { pending!.date = date(row, source: source, year: year, now: now) }
        }
        flush()
        return (entries, refunded)
    }

    private static func title(_ row: String, source: Source) -> Pending? {
        let name: Substring, number: Substring
        var isIncome = false
        switch source {
        case .paypay:
            guard let m = row.wholeMatch(of: /(.+?)\s+([\d,]+)\s*円\s*[>›]?/) else { return nil }
            (name, number) = (m.1, m.2)
            isIncome = ["受け取", "受取", "返金"].contains { name.contains($0) }
        case .alipay:
            guard let m = row.firstMatch(of: /([+\-−])\s*(\d[\d,]*\.\d{2})\s*$/) else { return nil }
            (name, number) = (row[..<m.range.lowerBound], m.2)
            isIncome = m.1 == "+"
        case .wechat:
            // 金额后面偶尔多认出一个数字或竖线（侧边滑块）。
            guard let m = row.firstMatch(of: /([+\-−])\s*(\d[\d,]*\.\d{2})\d?\s*[|>›①]?\s*$/) else { return nil }
            (name, number) = (row[..<m.range.lowerBound], m.2)
            isIncome = m.1 == "+"
        }
        guard let amount = Double(number.replacingOccurrences(of: ",", with: "")) else { return nil }
        return Pending(name: clean(String(name)), amount: amount, isIncome: isIncome)
    }

    /// 去掉图标被认成的字和截断用的省略号。
    private static func clean(_ name: String) -> String {
        var s = name.trimmingCharacters(in: .whitespaces)
        if let m = s.prefixMatch(of: /(日|淘|天猫|E)\s{2,}/) { s.removeSubrange(m.range) }
        while let last = s.last, ".…⋯ ".contains(last) { s.removeLast() }
        return s.isEmpty ? "未知商家" : s
    }

    private static func date(_ row: String, source: Source, year: Int?, now: Date) -> Date? {
        let calendar = Calendar(identifier: .gregorian)
        func make(_ y: Int, _ month: Substring, _ day: Substring, _ hour: Substring, _ minute: Substring) -> Date? {
            let c = DateComponents(year: y, month: Int(month), day: Int(day), hour: Int(hour), minute: Int(minute))
            return calendar.date(from: c)
        }
        /// 截图上没有年份时，取不晚于今天的最近一年。
        func recent(_ month: Substring, _ day: Substring, _ hour: Substring, _ minute: Substring) -> Date? {
            let y = calendar.component(.year, from: now)
            guard let d = make(y, month, day, hour, minute) else { return nil }
            return d > now.addingTimeInterval(86400) ? make(y - 1, month, day, hour, minute) : d
        }
        switch source {
        case .paypay:
            guard let m = row.firstMatch(of: /(20\d{2})年\s*(\d{1,2})月\s*(\d{1,2})日\s*(\d{1,2})時\s*(\d{1,2})分/) else { return nil }
            return Int(m.1).flatMap { make($0, m.2, m.3, m.4, m.5) }
        case .alipay:
            // 日期和时间之间的空格有时认不出来：11-2106:53
            guard let m = row.firstMatch(of: /(\d{1,2})-(\d{2})\s*(\d{2}):(\d{2})/) else { return nil }
            return recent(m.1, m.2, m.3, m.4)
        case .wechat:
            guard let m = row.firstMatch(of: /(\d{1,2})月\s*(\d{1,2})日\s*(\d{1,2}):(\d{2})/) else { return nil }
            if let year { return make(year, m.1, m.2, m.3, m.4) }
            return recent(m.1, m.2, m.3, m.4)
        }
    }

    private static let alipayCategories = ["日用百货": "日用品", "餐饮美食": "外食", "交通出行": "交通", "服饰装扮": "服装"]

    private static func category(of name: String) -> String {
        let n = name.lowercased()
        let rules: [(String, [String])] = [
            ("外食", ["マクドナルド", "麦当劳", "肯德基", "すき家", "吉野家", "餐", "飯", "饭", "食堂", "拉面", "ラーメン", "渝", "唐玉堂", "咖啡", "カフェ"]),
            ("交通", ["cycling", "顺丰", "滴滴", "地铁", "鉄道", "タクシー", "suica"]),
            ("日用品", ["ホーム", "vivahome", "ダイソー", "daiso", "ドラッグ", "薬局"]),
            ("服装", ["ユニクロ", "uniqlo", "しまむら", "ムラサキスポーツ"]),
        ]
        return rules.first { $0.1.contains { n.contains($0) } }?.0 ?? "其他"
    }
}
