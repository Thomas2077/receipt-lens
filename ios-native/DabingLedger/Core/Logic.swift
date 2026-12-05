import Foundation

// MARK: - 统计

struct GroupRow: Identifiable {
    var group: String
    var value: Int
    var prev: Int
    var share: Double
    var id: String { group }
    var change: Double? { prev > 0 ? Double(value - prev) / Double(prev) : nil }
}

struct DayTotal {
    var expense = 0
    var income = 0
    var receipts: [ReceiptData] = []
    var incomes: [IncomeData] = []
}

struct PricePoint: Hashable {
    var store: String
    var date: Date
    var price: Int
}

struct Product: Identifiable {
    var id: String
    var name: String
    var chineseName: String
    var category: String
    var history: [PricePoint]
}

func normalized(_ s: String) -> String {
    s.precomposedStringWithCompatibilityMapping.lowercased().filter { !$0.isWhitespace }
}

/// 商品合并键：NFKC、平假名转片假名、去空格和问号。
func productKey(_ name: String) -> String {
    let n = name.precomposedStringWithCompatibilityMapping
    let kana = n.applyingTransform(.hiraganaToKatakana, reverse: false) ?? n
    return kana.filter { !$0.isWhitespace && $0 != "?" && $0 != "？" }.lowercased()
}

extension ReceiptItem {
    func matches(_ keyword: String) -> Bool {
        let k = normalized(keyword)
        return k.isEmpty || [originalName, translatedName, category, groupOf(category)].contains { normalized($0).contains(k) }
    }
}

enum Stats {
    static func receipts(_ all: [ReceiptData], in month: Date, upTo day: Int? = nil) -> [ReceiptData] {
        all.filter { $0.date.sameMonth(month) && (day == nil || $0.date.dayNumber <= day!) }
            .sorted { $0.date > $1.date }
    }
    static func total(_ all: [ReceiptData], in month: Date, upTo day: Int? = nil) -> Int {
        receipts(all, in: month, upTo: day).reduce(0) { $0 + $1.total }
    }
    static func incomes(_ all: [IncomeData], in month: Date) -> [IncomeData] {
        all.filter { $0.date.sameMonth(month) }.sorted { $0.date > $1.date }
    }
    /// 与上月相比；本月没过完时和上月同期比。
    static func changeRate(_ all: [ReceiptData], month: Date) -> Double? {
        let upTo = month.sameMonth(Date()) ? Date().dayNumber : nil
        let prev = total(all, in: month.addingMonths(-1), upTo: upTo)
        guard prev > 0 else { return nil }
        return Double(total(all, in: month, upTo: upTo) - prev) / Double(prev)
    }
    static func groupTotals(_ list: [ReceiptData]) -> [String: Int] {
        var out: [String: Int] = [:]
        for r in list { for i in r.items { out[groupOf(i.category), default: 0] += i.price } }
        return out
    }
    static func compare(_ current: [ReceiptData], _ previous: [ReceiptData]) -> [GroupRow] {
        let now = groupTotals(current), before = groupTotals(previous)
        let total = now.values.reduce(0, +)
        return allGroups.map { g in
            GroupRow(group: g, value: now[g] ?? 0, prev: before[g] ?? 0, share: total > 0 ? Double(now[g] ?? 0) / Double(total) : 0)
        }
        .filter { $0.value > 0 || $0.prev > 0 }
        .sorted { ($0.value, $0.prev) > ($1.value, $1.prev) }
    }
    static func daily(_ receiptList: [ReceiptData], _ incomeList: [IncomeData], month: Date) -> [Int: DayTotal] {
        var days: [Int: DayTotal] = [:]
        for r in receipts(receiptList, in: month) {
            days[r.date.dayNumber, default: DayTotal()].expense += r.total
            days[r.date.dayNumber]!.receipts.append(r)
        }
        for i in incomes(incomeList, in: month) {
            days[i.date.dayNumber, default: DayTotal()].income += i.amount
            days[i.date.dayNumber]!.incomes.append(i)
        }
        return days
    }
    static func storeVisits(_ list: [ReceiptData]) -> [(store: String, visits: Int, total: Int)] {
        Dictionary(grouping: list, by: \.store)
            .map { (store: $0.key, visits: $0.value.count, total: $0.value.reduce(0) { $0 + $1.total }) }
            .sorted { $0.visits > $1.visits }
    }

    static func products(_ list: [ReceiptData]) -> [Product] {
        var map: [String: Product] = [:]
        for r in list.sorted(by: { $0.date < $1.date }) {
            for i in r.items {
                // 税不是商品，不进价格追踪（旧记录里可能有）。
                guard let key = i.productId, i.category != "税", !Tax.isTaxLine(i.originalName) else { continue }
                var p = map[key] ?? Product(id: key, name: i.originalName, chineseName: i.translatedName, category: i.category, history: [])
                p.history.append(PricePoint(store: r.store, date: r.date, price: i.unitPrice))
                p.category = i.category
                map[key] = p
            }
        }
        return map.values.sorted { ($0.history.count, $0.id) > ($1.history.count, $1.id) }
    }
    static func recent(_ history: [PricePoint], anchor: Date = Date()) -> [PricePoint] {
        let from = anchor.addingMonths(-5)
        return history.filter { $0.date >= from }
    }
    /// 近 6 个月没买过就显示最后一次购买前的 6 个月。
    static func display(_ p: Product) -> (history: [PricePoint], anchor: Date, recent: Bool) {
        let r = recent(p.history)
        if !r.isEmpty { return (r, Date(), true) }
        let last = p.history.last?.date ?? Date()
        return (recent(p.history, anchor: last), last, false)
    }
    /// 每月取最低单价。
    static func monthly(_ history: [PricePoint], anchor: Date) -> [(month: Date, price: Int?)] {
        (0..<6).map { k in
            let m = anchor.addingMonths(k - 5)
            return (m, history.filter { $0.date.sameMonth(m) }.map(\.price).min())
        }
    }
    static func priceChange(_ history: [PricePoint], anchor: Date = Date()) -> Double? {
        let s = monthly(history, anchor: anchor).compactMap(\.price)
        guard s.count >= 2, s[0] > 0 else { return nil }
        return Double(s[s.count - 1] - s[0]) / Double(s[0])
    }
    static func cheapest(_ history: [PricePoint]) -> [(store: String, price: Int)] {
        var latest: [String: Int] = [:]
        for h in history { latest[h.store] = h.price }
        return latest.map { (store: $0.key, price: $0.value) }.sorted { $0.price < $1.price }
    }
}

// MARK: - 重复小票

/// 不看店名（最容易识别错），只看结账时间到秒相同、金额相同。
enum Duplicates {
    static func pairKey(_ a: String, _ b: String) -> String { a < b ? "\(a)|\(b)" : "\(b)|\(a)" }
    static func pairs(_ ids: [String]) -> [String] {
        ids.indices.flatMap { i in ids.indices.filter { $0 > i }.map { pairKey(ids[i], ids[$0]) } }
    }
    private static func second(_ d: Date) -> Int { Int(d.timeIntervalSince1970.rounded(.down)) }
    private static func sameAmount(_ a: ReceiptData, _ b: ReceiptData) -> Bool {
        a.total == b.total || (a.printedTotal > 0 && a.printedTotal == b.printedTotal)
    }
    static func find(for c: ReceiptData, in list: [ReceiptData], ignored: Set<String>) -> [ReceiptData] {
        list.filter { $0.id != c.id && second($0.date) == second(c.date) && sameAmount(c, $0) && !ignored.contains(pairKey(c.id, $0.id)) }
    }
    static func groups(_ list: [ReceiptData], ignored: Set<String>) -> [[ReceiptData]] {
        var result: [[ReceiptData]] = []
        for bucket in Dictionary(grouping: list, by: { second($0.date) }).values where bucket.count > 1 {
            var sets: [[ReceiptData]] = []
            for r in bucket {
                let linked = sets.indices.filter { s in
                    sets[s].contains { sameAmount($0, r) && !ignored.contains(pairKey($0.id, r.id)) }
                }
                var merged = [r]
                for s in linked.reversed() { merged += sets.remove(at: s) }
                sets.append(merged)
            }
            result += sets.filter { $0.count > 1 }
        }
        return result.sorted { $0[0].date > $1[0].date }
    }
}

// MARK: - 截图重叠

struct ShotLine {
    var image: Int
    var name: String
    var price: Double
    var quantity: Int
    var orderId: String
    var orderDate: String
}

enum Overlap {
    private static func clean(_ s: String) -> String {
        s.precomposedStringWithCompatibilityMapping.lowercased()
            .filter { !$0.isWhitespace && !".…·,，、()（）[]【】-".contains($0) }
    }
    private static func sameName(_ a: String, _ b: String) -> Bool {
        let x = clean(a), y = clean(b)
        if x == y { return true }
        let (short, long) = x.count < y.count ? (x, y) : (y, x)
        return short.count >= 8 && long.hasPrefix(short)
    }
    private static func compatible(_ a: String, _ b: String) -> Bool { a.isEmpty || b.isEmpty || a == b }

    /// true = 很可能是前面某张截图里已经出现过的行。
    static func find(_ lines: [ShotLine]) -> [Bool] {
        var flags = Array(repeating: false, count: lines.count)
        var claimed = Set<String>()
        for (i, line) in lines.enumerated() {
            let match = lines.indices.first { j in
                let o = lines[j]
                return !flags[j] && o.image < line.image && !claimed.contains("\(line.image):\(j)")
                    && o.price == line.price && o.quantity == line.quantity
                    && compatible(o.orderId, line.orderId) && compatible(o.orderDate, line.orderDate)
                    && sameName(o.name, line.name)
            }
            if let match {
                flags[i] = true
                claimed.insert("\(line.image):\(match)")
            }
        }
        return flags
    }
}

// MARK: - 消费税

enum Tax {
    static func isTaxLine(_ name: String) -> Bool {
        let n = name.precomposedStringWithCompatibilityMapping.filter { !$0.isWhitespace }
        return n.range(of: "^[(（]?(内|外)?(消費)?税(額|等)?[)）]?(\\d+%)?", options: .regularExpression) != nil
            && !n.contains("税込") && !n.contains("税抜")
    }
    /// 价格是税前时要摊进去的税额。
    static func amount(_ items: [ReceiptItem], printedTotal: Int, tax: Int, included: Bool) -> Int {
        let sum = items.reduce(0) { $0 + $1.price }
        let diff = printedTotal - sum
        let plausible = diff > 0 && diff <= Int((Double(sum) * 0.1).rounded(.up)) + 2
        // 商品加起来已经等于合计，就不能再加一次税。
        if printedTotal > 0 && diff == 0 { return 0 }
        // 差额正好是印的税额：不管模型怎么说，价格都是税前的。
        if printedTotal > 0 && plausible && tax > 0 && abs(diff - tax) <= 2 { return diff }
        if included { return 0 }
        if tax > 0 { return tax }
        return printedTotal > 0 && plausible ? diff : 0
    }
    /// 按金额比例分摊（最大余数法）。
    static func include(_ items: [ReceiptItem], tax: Int) -> [ReceiptItem] {
        let base = items.reduce(0) { $0 + max(0, $1.price) }
        guard tax > 0, base > 0 else { return items }
        let exact = items.map { Double(max(0, $0.price)) * Double(tax) / Double(base) }
        var share = exact.map { Int($0.rounded(.down)) }
        var left = tax - share.reduce(0, +)
        for i in exact.indices.sorted(by: { exact[$0] - Double(share[$0]) > exact[$1] - Double(share[$1]) }) where left > 0 {
            share[i] += 1
            left -= 1
        }
        return items.indices.map { i in
            var item = items[i]
            item.price += share[i]
            return item
        }
    }
}

// MARK: - 日文商品词典

enum Translator {
    private static let entries: [(String, String, String)] = [
        ("鶏むね|鶏ムネ|ムネ肉", "鸡胸肉", "肉类"), ("鶏もも|鶏モモ|モモ肉", "鸡腿肉", "肉类"), ("豚バラ", "五花肉", "肉类"),
        ("豚こま|豚コマ|豚小間", "猪肉片", "肉类"), ("ひき肉|挽肉|ミンチ", "肉末", "肉类"), ("牛肉|牛カルビ|牛こま", "牛肉", "肉类"),
        ("ベーコン", "培根", "肉类"), ("ウインナー|ソーセージ", "香肠", "肉类"), ("卵|たまご|玉子|タマゴ", "鸡蛋", "蛋"),
        ("ブロッコリー", "西兰花", "蔬菜"), ("キャベツ", "卷心菜", "蔬菜"), ("玉ねぎ|玉葱|たまねぎ|タマネギ", "洋葱", "蔬菜"),
        ("にんじん|人参|ニンジン", "胡萝卜", "蔬菜"), ("じゃがいも|ジャガイモ|馬鈴薯", "土豆", "蔬菜"), ("もやし|モヤシ", "豆芽", "蔬菜"),
        ("トマト", "番茄", "蔬菜"), ("ほうれん草|ホウレンソウ", "菠菜", "蔬菜"), ("きゅうり|キュウリ|胡瓜", "黄瓜", "蔬菜"),
        ("ねぎ|ネギ", "葱", "蔬菜"), ("バナナ", "香蕉", "蔬菜"), ("りんご|リンゴ", "苹果", "蔬菜"), ("豆腐|トウフ", "豆腐", "豆制品"),
        ("納豆|ナットウ", "纳豆", "豆制品"), ("油揚|厚揚", "油豆腐", "豆制品"), ("鮭|サーモン", "三文鱼", "海鲜"), ("えび|海老|エビ", "虾", "海鲜"),
        ("さば|鯖|サバ", "鲭鱼", "海鲜"), ("牛乳|ミルク", "牛奶", "乳制品"), ("ヨーグルト", "酸奶", "乳制品"), ("チーズ", "奶酪", "乳制品"),
        ("食パン|パン", "面包", "主食"), ("うどん|ウドン", "乌冬面", "主食"), ("パスタ|スパゲ", "意面", "主食"), ("ラーメン", "拉面", "主食"),
        ("米|ごはん|ゴハン", "大米", "主食"), ("ポテトチップス|ポテチ", "薯片", "零食"), ("チョコ", "巧克力", "零食"), ("アイス", "冰淇淋", "零食"),
        ("クッキー|ビスケット", "饼干", "零食"), ("お茶|緑茶|オチャ", "茶饮料", "饮料"), ("コーヒー", "咖啡", "饮料"), ("ジュース", "果汁", "饮料"),
        ("ビール", "啤酒", "饮料"), ("天然水|水", "矿泉水", "饮料"), ("醤油|しょうゆ|ショウユ", "酱油", "调味料"), ("味噌|みそ|ミソ", "味噌", "调味料"),
        ("砂糖|サトウ", "白糖", "调味料"), ("マヨネーズ", "蛋黄酱", "调味料"), ("塩", "盐", "调味料"), ("油|オイル", "食用油", "调味料"),
        ("トイレットペーパー|トイレット", "卫生纸", "日用品"), ("ティッシュ", "纸巾", "日用品"), ("洗剤", "洗涤剂", "日用品"),
        ("シャンプー", "洗发水", "日用品"), ("ゴミ袋", "垃圾袋", "日用品"), ("ラップ", "保鲜膜", "日用品"),
        ("弁当|ベントウ", "便当", "外食"), ("おにぎり|オニギリ", "饭团", "外食"),
    ]
    private static let quantities: [(String, String)] = [
        ("(\\d+)\\s*個入", "$1个装"), ("(\\d+(?:\\.\\d+)?)\\s*[kK][gG]", "$1公斤"), ("(\\d+)\\s*[gG](?![a-zA-Z])", "$1克"),
        ("(\\d+)\\s*P(?![a-zA-Z])", "$1盒装"), ("(\\d+)\\s*ロール", "$1卷"), ("(\\d+)\\s*枚", "$1片"), ("(\\d+)\\s*本", "$1根"),
        ("(\\d+)\\s*[mM][lL]", "$1毫升"), ("(\\d+(?:\\.\\d+)?)\\s*L(?![a-zA-Z])", "$1升"),
    ]

    static func translate(_ name: String) -> (zh: String, category: String)? {
        let t = name.precomposedStringWithCompatibilityMapping
        guard let e = entries.first(where: { $0.0.split(separator: "|").contains { t.contains($0) } }) else { return nil }
        for (pattern, template) in quantities {
            if let r = t.range(of: pattern, options: .regularExpression) {
                let suffix = String(t[r]).replacingOccurrences(of: pattern, with: template, options: .regularExpression)
                return ("\(e.1) \(suffix)", e.2)
            }
        }
        return (e.1, e.2)
    }
}
