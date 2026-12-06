import Foundation
import Observation
import SwiftData
import UIKit

/// 图片放在 Documents/receipts，记录里只存文件名。
enum Images {
    static var folder: URL {
        let url = URL.documentsDirectory.appending(path: "receipts", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
    static func url(_ ref: String) -> URL { folder.appending(path: (ref as NSString).lastPathComponent) }
    static func load(_ ref: String?) -> UIImage? { ref.flatMap { UIImage(contentsOfFile: url($0).path) } }
    static func delete(_ ref: String) { try? FileManager.default.removeItem(at: url(ref)) }

    /// 缩到长边 1600 的 JPEG。
    static func jpeg(_ image: UIImage, maxSide: CGFloat = 1600) -> Data? {
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format)
            .jpegData(withCompressionQuality: 0.7) { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
    }
    static func save(_ data: Data) -> String? {
        let name = "\(newID()).jpg"
        return (try? data.write(to: url(name))) != nil ? name : nil
    }
}

/// 唯一的数据入口：SwiftData 存储，内存里放值类型给界面用。
@Observable @MainActor final class Store {
    // 必须一直持有容器：context 不会替我们留住它，容器一释放，下次读写就崩溃。
    @ObservationIgnored private let container: ModelContainer
    private var context: ModelContext { container.mainContext }
    private(set) var receipts: [ReceiptData] = []
    private(set) var incomes: [IncomeData] = []
    private(set) var ignored: Set<String> = []

    var currency: String {
        didSet { Money.home = currency; defaults.set(currency, forKey: "currency") }
    }
    var monthlyBudget: Int {
        didSet { defaults.set(monthlyBudget, forKey: "monthlyBudget") }
    }
    /// 固定月收入，0 表示没设置。只用来算储蓄率，不生成收入记录。
    var monthlyIncome: Int {
        didSet { defaults.set(monthlyIncome, forKey: "monthlyIncome") }
    }
    /// 固定支出规则（房租、话费等），到日子自动记账。不在备份里。
    var recurring: [RecurringRule] {
        didSet { Store.saveRecurring(recurring) }
    }
    /// 每个大类的月预算（记账货币的最小单位），没设的大类不限。不在备份里。
    var categoryBudgets: [String: Int] {
        didSet { defaults.set(try? JSONEncoder().encode(categoryBudgets), forKey: "categoryBudgets") }
    }
    /// 账户和余额。不在备份里。
    var accounts: [Account] {
        didSet { Store.saveAccounts(accounts) }
    }
    var cyber: Bool {
        didSet { defaults.set(cyber, forKey: "cyber") }
    }
    @ObservationIgnored private let defaults = UserDefaults.standard

    init(container: ModelContainer) {
        self.container = container
        let saved = UserDefaults.standard.string(forKey: "currency")
        let code = saved ?? Money.device
        currency = code
        Money.home = code
        let budget = UserDefaults.standard.integer(forKey: "monthlyBudget")
        monthlyBudget = budget > 0 ? budget : Money.minor(Double(Money.info(code).budget), code)
        monthlyIncome = UserDefaults.standard.integer(forKey: "monthlyIncome")
        cyber = UserDefaults.standard.bool(forKey: "cyber")
        recurring = Store.loadRecurring()
        accounts = Store.loadAccounts()
        categoryBudgets = UserDefaults.standard.data(forKey: "categoryBudgets").flatMap { try? JSONDecoder().decode([String: Int].self, from: $0) } ?? [:]
        defaults.set(code, forKey: "currency")
        reload()
        postRecurring()
    }

    var theme: Theme { cyber ? .cyber : .normal }

    private func records<T: PersistentModel>(_ type: T.Type) -> [T] {
        (try? context.fetch(FetchDescriptor<T>())) ?? []
    }

    private func reload() {
        receipts = records(ReceiptRecord.self).compactMap(\.value).sorted { $0.date > $1.date }
        incomes = records(IncomeRecord.self).map(\.value).sorted { $0.date > $1.date }
        ignored = Set(records(IgnoredPair.self).map(\.key))
        publishToday()
    }

    private func commit() {
        try? context.save()
        reload()
    }

    private func put(_ r: ReceiptData) {
        if let old = records(ReceiptRecord.self).first(where: { $0.id == r.id }) { old.update(r) }
        else { context.insert(ReceiptRecord(r)) }
    }
    private func put(_ i: IncomeData) {
        if let old = records(IncomeRecord.self).first(where: { $0.id == i.id }) { old.update(i) }
        else { context.insert(IncomeRecord(i)) }
    }
    private func remove(_ ids: Set<String>) {
        records(ReceiptRecord.self).filter { ids.contains($0.id) }.forEach { context.delete($0) }
    }

    // MARK: - 小票

    @discardableResult
    func save(_ draft: ReceiptData, confirmed: Bool, mergeInto: String? = nil, store: String? = nil, notDuplicateOf: [String] = [], trackPrices: Bool = true) -> ReceiptData {
        var r = draft
        let target = receipts.first { $0.id == mergeInto }
        if let target {
            r.id = target.id
            r.date = target.date
            r.mergeBackup = MergeBackup(at: Date(), previous: target, removed: [])
        }
        let name = (store ?? r.store).trimmingCharacters(in: .whitespacesAndNewlines)
        r.store = name.isEmpty ? "未知店铺" : name
        r.isConfirmed = confirmed
        r.items = r.items.map { item in
            var i = item
            i.maybeDuplicate = nil
            i.productId = i.isUncertain || !trackPrices ? nil : productKey(i.originalName)
            return i
        }
        put(r)
        insertIgnored(notDuplicateOf.isEmpty ? [] : Duplicates.pairs([r.id] + notDuplicateOf))
        commit()
        return r
    }

    func deleteReceipt(_ id: String) {
        receipts.first { $0.id == id }?.imageRefs.forEach(Images.delete)
        remove([id])
        commit()
    }

    func merge(keep: String, remove ids: [String], store: String) {
        guard var r = receipts.first(where: { $0.id == keep }) else { return }
        let removed = receipts.filter { ids.contains($0.id) && $0.id != keep }
        let previous = r
        if !store.trimmingCharacters(in: .whitespaces).isEmpty { r.store = store }
        r.mergeBackup = MergeBackup(at: Date(), previous: previous, removed: removed)
        remove(Set(removed.map(\.id)))
        put(r)
        commit()
    }

    func undoMerge(_ id: String) {
        guard let current = receipts.first(where: { $0.id == id }), let b = current.mergeBackup else { return }
        let restored = [b.previous] + b.removed
        let used = Set(restored.flatMap(\.imageRefs))
        if let image = current.imageUri, !used.contains(image) { Images.delete(image) }
        if !restored.contains(where: { $0.id == id }) { remove([id]) }
        restored.forEach { put($0) }
        insertIgnored(Duplicates.pairs(restored.map(\.id)))
        commit()
    }

    private func insertIgnored(_ keys: [String]) {
        for k in Set(keys) where !ignored.contains(k) { context.insert(IgnoredPair(key: k)) }
    }
    func ignoreDuplicates(_ ids: [String]) {
        insertIgnored(Duplicates.pairs(ids))
        commit()
    }

    // MARK: - 收入

    func save(_ income: IncomeData) {
        put(income)
        commit()
    }
    func deleteIncome(_ id: String) {
        records(IncomeRecord.self).filter { $0.id == id }.forEach { context.delete($0) }
        commit()
    }

    // MARK: - 货币与清空

    /// 任何一个汇率拿不到就抛错，什么都不改。
    func changeCurrency(to: String) async throws {
        let from = currency
        guard from != to else { return }
        var cache: [String: Double] = [:]
        func lookup(_ a: String, _ b: String, _ date: Date?) async throws -> Double {
            let key = "\(a)-\(b)-\(date.map(Fmt.day) ?? "")"
            if let hit = cache[key] { return hit }
            guard let rate = await Rates.fetch(from: a, to: b, date: date) else {
                throw AppError("拿不到汇率，检查网络后再试一次。金额没有改动。")
            }
            cache[key] = rate
            return rate
        }
        let budgetRate = try await lookup(from, to, nil)
        var newReceipts: [ReceiptData] = []
        for r in receipts { newReceipts.append(try await Convert.receipt(r, from: from, to: to) { try await lookup($0, $1, $2) }) }
        var newIncomes: [IncomeData] = []
        for i in incomes { newIncomes.append(try await Convert.income(i, from: from, to: to) { try await lookup($0, $1, $2) }) }
        let budget = max(1, (Money.major(monthlyBudget, from) * budgetRate).rounded())
        newReceipts.forEach { put($0) }
        newIncomes.forEach { put($0) }
        let salary = Money.major(monthlyIncome, from) * budgetRate
        currency = to
        monthlyIncome = Money.minor(salary.rounded(), to)
        recurring = recurring.map { rule in
            var r = rule
            r.amount = Money.minor((Money.major(rule.amount, from) * budgetRate * 100).rounded() / 100, to)
            return r
        }
        accounts = accounts.map { a in
            var b = a
            b.balance = Money.minor((Money.major(a.balance, from) * budgetRate * 100).rounded() / 100, to)
            return b
        }
        categoryBudgets = categoryBudgets.mapValues { Money.minor((Money.major($0, from) * budgetRate).rounded(), to) }
        monthlyBudget = Money.minor(budget, to)
        commit()
    }

    private func wipe() {
        records(ReceiptRecord.self).forEach { context.delete($0) }
        records(IncomeRecord.self).forEach { context.delete($0) }
        records(IgnoredPair.self).forEach { context.delete($0) }
    }

    func clearAll() {
        receipts.flatMap(\.imageRefs).forEach(Images.delete)
        wipe()
        monthlyIncome = 0
        recurring = []
        categoryBudgets = [:]
        accounts = []
        let device = Money.device
        if device != currency {
            currency = device
            monthlyBudget = Money.minor(Double(Money.info(device).budget), device)
        }
        commit()
    }

    // MARK: - 备份（和旧版 JSON 格式通用）

    func exportBackup(includeImages: Bool) throws -> URL {
        var images: [String: String] = [:]
        if includeImages {
            for ref in Set(receipts.flatMap(\.imageRefs)) {
                if let data = try? Data(contentsOf: Images.url(ref)) { images[ref] = data.base64EncodedString() }
            }
        }
        let file = BackupFile(
            app: "receipt-lens", schemaVersion: 1, exportedAt: Date(), receipts: receipts, incomes: incomes,
            settings: .init(monthlyBudget: monthlyBudget, accent: "green", currency: currency),
            ignoredDuplicates: Array(ignored), images: images)
        let url = URL.temporaryDirectory.appending(path: "backup_\(Fmt.day(Date()))\(includeImages ? "_images" : "").json")
        try BackupFile.encoder.encode(file).write(to: url)
        return url
    }

    func importBackup(_ file: BackupFile, replace: Bool) throws -> (receipts: Int, incomes: Int) {
        let incoming = file.settings?.currency ?? "JPY"
        let hasData = !receipts.isEmpty || !incomes.isEmpty
        if !replace && hasData && incoming != currency {
            throw AppError("备份是\(Money.name(incoming))记的账，和现在的货币不同，不能合并。可以选「覆盖现有数据」。")
        }
        for (ref, base64) in file.images ?? [:] {
            if let data = Data(base64Encoded: base64) { try? data.write(to: Images.url(ref)) }
        }
        if replace { wipe(); try context.save(); reload() }
        if replace || !hasData {
            currency = incoming
            if replace, let budget = file.settings?.monthlyBudget { monthlyBudget = max(1, budget) }
        }
        let haveReceipts = Set(receipts.map(\.id)), haveIncomes = Set(incomes.map(\.id))
        let newReceipts = file.receipts.filter { !haveReceipts.contains($0.id) }
        let newIncomes = (file.incomes ?? []).filter { !haveIncomes.contains($0.id) && $0.amount > 0 }
        for var r in newReceipts {
            r.imageUri = r.imageUri.flatMap { Images.load($0) == nil ? nil : ($0 as NSString).lastPathComponent }
            put(r)
        }
        newIncomes.forEach { put($0) }
        insertIgnored(file.ignoredDuplicates ?? [])
        commit()
        return (newReceipts.count, newIncomes.count)
    }
}

struct BackupFile: Codable {
    struct Settings: Codable {
        var monthlyBudget: Int
        var accent: String?
        var currency: String?
    }
    var app: String
    var schemaVersion: Int
    var exportedAt: Date?
    var receipts: [ReceiptData]
    var incomes: [IncomeData]?
    var settings: Settings?
    var ignoredDuplicates: [String]?
    var images: [String: String]?

    /// 旧版的日期是带毫秒的 ISO 字符串。
    static var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .custom { date, encoder in
            var c = encoder.singleValueContainer()
            try c.encode(date.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true)))
        }
        return e
    }
    static var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { decoder in
            let c = try decoder.singleValueContainer()
            let s = try c.decode(String.self)
            if let date = try? Date(s, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) { return date }
            if let date = try? Date(s, strategy: .iso8601) { return date }
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "bad date")
        }
        return d
    }

    static func parse(_ data: Data) throws -> BackupFile {
        guard let file = try? decoder.decode(BackupFile.self, from: data), file.app == "receipt-lens" else {
            throw AppError("这不是「大饼记账」导出的备份文件，或者文件已经损坏。")
        }
        guard file.schemaVersion <= 1 else { throw AppError("这个备份来自更新版本的 App，请先更新 App 再导入。") }
        return file
    }
}
