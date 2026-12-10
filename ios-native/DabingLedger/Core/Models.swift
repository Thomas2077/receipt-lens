import Foundation
import SwiftData

/// 以前分得很细的食材分类，现在统一叫「食品」；旧记录读出来时换过来。
func mergedCategory(_ category: String) -> String {
    ["食材", "肉类", "蛋", "蔬菜", "豆制品", "海鲜", "乳制品", "主食", "调味料"].contains(category) ? "食品" : category
}
let builtinCategories = ["食品", "零食", "饮料", "日用品", "交通", "服装", "外食", "房租", "水电", "燃气", "话费", "税", "其他"]
private let builtinGroups = ["食品", "零食饮料", "日用品", "交通", "服装", "外食", "固定支出", "其他"]

/// 用户自己加的分类。
enum CustomCategories {
    private static let key = "customCategories"
    /// 以前自己加过、现在已经内置的名字（比如「房租」）不再重复列出。
    static var all: [String] { (UserDefaults.standard.stringArray(forKey: key) ?? []).filter { !builtinCategories.contains($0) } }
    /// 内置分类不能改名删除（统计归类和图标靠它），但可以收起来不在选择里出现。「其他」「税」一直保留。
    private static let hiddenKey = "hiddenCategories"
    static var hidden: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: hiddenKey) ?? []) }
        set { UserDefaults.standard.set(Array(newValue), forKey: hiddenKey) }
    }
    /// 能不能把自己加的分类改成这个名字：不能空、不能和已有的重名。返回整理后的名字。
    static func renamed(_ old: String, to name: String) -> String? {
        let n = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(8))
        if n.isEmpty || builtinCategories.contains(n) || builtinGroups.contains(n) || all.contains(n) { return nil }
        UserDefaults.standard.set(all.map { $0 == old ? n : $0 }, forKey: key)
        setIcon(icons[old], for: n)
        setIcon(nil, for: old)
        return n
    }
    static func remove(_ name: String) {
        UserDefaults.standard.set(all.filter { $0 != name }, forKey: key)
        setIcon(nil, for: name)
    }

    /// 自己加的分类选的图标：分类名 → 内置像素图标的名字。
    private static let iconKey = "categoryIcons"
    static var icons: [String: String] { UserDefaults.standard.dictionary(forKey: iconKey) as? [String: String] ?? [:] }
    static func setIcon(_ icon: String?, for name: String) {
        var next = icons
        next[name] = icon
        UserDefaults.standard.set(next, forKey: iconKey)
    }

    /// 返回实际使用的名字；空白返回 nil，重名直接用已有的。
    static func add(_ name: String) -> String? {
        let n = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(8))
        if n.isEmpty { return nil }
        if !builtinCategories.contains(n) && !builtinGroups.contains(n) && !all.contains(n) {
            UserDefaults.standard.set(all + [n], forKey: key)
        }
        return n
    }

    static func reset() {
        UserDefaults.standard.removeObject(forKey: key)
        UserDefaults.standard.removeObject(forKey: hiddenKey)
        UserDefaults.standard.removeObject(forKey: iconKey)
    }

    static func restore(categories incoming: [String]?, icons incomingIcons: [String: String]?, hidden incomingHidden: [String]?, replace: Bool) {
        var cleaned: [String] = []
        for raw in incoming ?? [] {
            let n = String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(8))
            if !n.isEmpty && !builtinCategories.contains(n) && !builtinGroups.contains(n) && !cleaned.contains(n) {
                cleaned.append(n)
            }
        }
        let validHidden = Set((incomingHidden ?? []).filter { builtinCategories.contains($0) && $0 != "其他" && $0 != "税" })
        if replace {
            UserDefaults.standard.set(cleaned, forKey: key)
            let validSet = Set(cleaned)
            let filteredIcons = (incomingIcons ?? [:]).filter { validSet.contains($0.key) && !$0.value.isEmpty }
            UserDefaults.standard.set(filteredIcons, forKey: iconKey)
            hidden = validHidden
        } else {
            var merged = all
            for c in cleaned where !merged.contains(c) { merged.append(c) }
            UserDefaults.standard.set(merged, forKey: key)
            let validSet = Set(merged)
            var nextIcons = icons
            for (k, v) in incomingIcons ?? [:] where validSet.contains(k) && !v.isEmpty && nextIcons[k] == nil {
                nextIcons[k] = v
            }
            UserDefaults.standard.set(nextIcons, forKey: iconKey)
        }
    }
}

var allCategories: [String] { builtinCategories + CustomCategories.all }
/// 自定义分类在统计里单独算一类。
var allGroups: [String] { builtinGroups + CustomCategories.all }
let incomeCategories = ["工资", "奖金", "其他"]
/// 模型识别用的完整列表（小票可能来自任何地方）。
let allPaymentMethods = ["现金", "信用卡", "PayPay", "支付宝", "微信", "交通卡", "电子钱包"]

/// 选支付方式 / 账户时显示的：日语或日本地区加 PayPay，中文或中国地区加支付宝和微信。
var paymentMethods: [String] {
    let language = Locale.preferredLanguages.first.map { Locale(identifier: $0).language.languageCode?.identifier } ?? nil
    let region = Locale.current.region?.identifier
    var list = ["现金", "信用卡"]
    if language == "ja" || region == "JP" { list.append("PayPay") }
    if language == "zh" || region == "CN" { list += ["支付宝", "微信"] }
    return list + ["交通卡", "电子钱包"]
}
let uncertainThreshold = 0.6

func groupOf(_ category: String) -> String {
    switch category {
    case "零食", "饮料": return "零食饮料"
    case "日用品", "交通", "服装", "外食": return category
    case "房租", "水电", "燃气", "话费": return "固定支出"
    case "税", "其他": return "其他"
    default:
        let name = mergedCategory(category)
        return allGroups.contains(name) ? name : "其他"
    }
}

func newID() -> String { UUID().uuidString.lowercased() }

/// 值类型：和旧版备份 JSON 一一对应，界面和算法都用它。
struct ReceiptItem: Codable, Identifiable, Hashable {
    var id = newID()
    var originalName: String
    var translatedName: String
    /// 英文名。以前的小票没有，显示时退回中文名。
    var englishName: String?
    var category: String = "其他"
    /// 记账货币的最小单位
    var price: Int
    var quantity: Int = 1
    var confidence: Double = 1
    var productId: String?
    var maybeDuplicate: Bool?
    var origPrice: Double?

    /// 按界面语言显示的商品名：中文、英文，日文就是小票上的原名。
    var shownName: String {
        let name: String
        switch Lang.current.resolved {
        case .ja: name = originalName
        case .en: name = englishName.flatMap { $0.isEmpty ? nil : $0 } ?? translatedName
        default: name = translatedName
        }
        return name.isEmpty ? originalName : name
    }

    var isUncertain: Bool { confidence < uncertainThreshold }
    var unitPrice: Int { quantity > 0 ? Int((Double(price) / Double(quantity)).rounded()) : price }
}

struct Fx: Codable, Hashable {
    var code: String
    var rate: Double
    var rates: [String: Double]?
}

struct MergeBackup: Codable, Hashable {
    var at: Date
    var previous: ReceiptData
    var removed: [ReceiptData]
}

/// `indirect`：合并备份里又嵌套着小票。
struct ReceiptData: Codable, Identifiable, Hashable {
    var id = newID()
    var store = ""
    var date = Date()
    var paymentMethod = "现金"
    var imageUri: String?
    var printedTotal = 0
    var isConfirmed = true
    var items: [ReceiptItem] = []
    private var backupBox: [MergeBackup]?
    var fx: Fx?
    var origTotal: Double?
    /// 所属账本的 id，空表示默认的个人账本。
    var ledger: String?
    /// 小票上印的消费税，商品价格保持小票上的原价，税单独记在这里（不是商品）。以前的小票把税摊进了商品，这一项是 0。
    var tax = 0

    var mergeBackup: MergeBackup? {
        get { backupBox?.first }
        set { backupBox = newValue.map { [$0] } }
    }

    var itemsTotal: Int { items.reduce(0) { $0 + $1.price } }
    var total: Int { itemsTotal + tax }
    var count: Int { items.reduce(0) { $0 + $1.quantity } }
    var uncertainCount: Int { items.filter(\.isUncertain).count }
    var totalMatches: Bool { printedTotal == 0 || printedTotal == total }
    var needsReview: Bool { !isConfirmed || uncertainCount > 0 }
    /// 本条和合并备份里用到的所有图片。
    var imageRefs: [String] {
        var refs = imageUri.map { [$0] } ?? []
        if let b = mergeBackup { refs += b.previous.imageRefs + b.removed.flatMap(\.imageRefs) }
        return refs
    }

    init() {}

    enum CodingKeys: String, CodingKey {
        case id, store, date, paymentMethod, imageUri, printedTotal, isConfirmed, items, mergeBackup, fx, origTotal, ledger, tax
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        date = try c.decode(Date.self, forKey: .date)
        store = (try? c.decode(String.self, forKey: .store)) ?? "未知店铺"
        paymentMethod = (try? c.decode(String.self, forKey: .paymentMethod)) ?? "现金"
        imageUri = try? c.decode(String.self, forKey: .imageUri)
        printedTotal = Int(((try? c.decode(Double.self, forKey: .printedTotal)) ?? 0).rounded())
        isConfirmed = (try? c.decode(Bool.self, forKey: .isConfirmed)) ?? true
        items = try c.decode([ReceiptItem].self, forKey: .items).map { item in
            var i = item
            i.category = mergedCategory(i.category)
            return i
        }
        backupBox = (try? c.decode(MergeBackup.self, forKey: .mergeBackup)).map { [$0] }
        fx = try? c.decode(Fx.self, forKey: .fx)
        origTotal = try? c.decode(Double.self, forKey: .origTotal)
        ledger = try? c.decode(String.self, forKey: .ledger)
        tax = (try? c.decode(Int.self, forKey: .tax)) ?? 0
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(store, forKey: .store)
        try c.encode(date, forKey: .date)
        try c.encode(paymentMethod, forKey: .paymentMethod)
        try c.encodeIfPresent(imageUri, forKey: .imageUri)
        try c.encode(printedTotal, forKey: .printedTotal)
        try c.encode(isConfirmed, forKey: .isConfirmed)
        try c.encode(items, forKey: .items)
        try c.encodeIfPresent(mergeBackup, forKey: .mergeBackup)
        try c.encodeIfPresent(fx, forKey: .fx)
        try c.encodeIfPresent(origTotal, forKey: .origTotal)
        try c.encodeIfPresent(ledger, forKey: .ledger)
        if tax != 0 { try c.encode(tax, forKey: .tax) }
    }
}

struct OrigAmount: Codable, Hashable {
    var code: String
    var rate: Double
    var rates: [String: Double]?
    var amount: Double
}

struct IncomeData: Codable, Identifiable, Hashable {
    var id = newID()
    var amount: Int
    var date = Date()
    var category = "工资"
    var note = ""
    var orig: OrigAmount?
    /// 收进哪个账户（对应支付方式的名字），不填就不算进账户余额。
    var account: String?
}

// MARK: - SwiftData

/// 小票整条存成一份 JSON（商品、汇率、合并备份都跟着走），另存日期用于排序。
@Model final class ReceiptRecord {
    @Attribute(.unique) var id: String
    var date: Date
    var store: String
    var payload: Data

    init(_ r: ReceiptData) {
        id = r.id
        date = r.date
        store = r.store
        payload = (try? JSONEncoder().encode(r)) ?? Data()
    }

    var value: ReceiptData? { try? JSONDecoder().decode(ReceiptData.self, from: payload) }

    func update(_ r: ReceiptData) {
        date = r.date
        store = r.store
        payload = (try? JSONEncoder().encode(r)) ?? payload
    }
}

@Model final class IncomeRecord {
    @Attribute(.unique) var id: String
    var amount: Int
    var date: Date
    var category: String
    var note: String
    var orig: Data?
    var account: String?

    init(_ i: IncomeData) {
        id = i.id
        amount = i.amount
        date = i.date
        category = i.category
        note = i.note
        account = i.account
        orig = i.orig.flatMap { try? JSONEncoder().encode($0) }
    }

    var value: IncomeData {
        IncomeData(id: id, amount: amount, date: date, category: category, note: note,
                   orig: orig.flatMap { try? JSONDecoder().decode(OrigAmount.self, from: $0) }, account: account)
    }

    func update(_ i: IncomeData) {
        account = i.account
        amount = i.amount
        date = i.date
        category = i.category
        note = i.note
        orig = i.orig.flatMap { try? JSONEncoder().encode($0) }
    }
}

@Model final class IgnoredPair {
    @Attribute(.unique) var key: String
    init(key: String) { self.key = key }
}
