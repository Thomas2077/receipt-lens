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
    /// 所有账本的小票。
    private(set) var allReceipts: [ReceiptData] = []
    /// 正在看的账本里的小票，App 里几乎所有页面都用这个。
    var receipts: [ReceiptData] {
        guard let current = currentLedger else { return personalReceipts }
        return allReceipts.filter { $0.ledger == current }
    }
    /// 个人账本：自己的，加上设了「计入个人账本」的那些账本。
    var personalReceipts: [ReceiptData] {
        let included = Set(ledgers.filter(\.includedInPersonal).map(\.id))
        return allReceipts.filter { $0.ledger == nil || included.contains($0.ledger!) }
    }
    /// 除了个人账本以外的账本，和正在看的那本（空是个人账本）。
    var ledgers: [Ledger] {
        didSet {
            Store.saveLedgers(ledgers)
            if !ledgers.contains(where: { $0.id == currentLedger }) { currentLedger = nil }
        }
    }
    var currentLedger: String? {
        didSet { defaults.set(currentLedger, forKey: "currentLedger") }
    }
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
    /// 固定收支规则（房租、话费、工资等），到日子自动记账。
    var recurring: [RecurringRule] {
        didSet { Store.saveRecurring(recurring) }
    }
    /// 每个大类的月预算（记账货币的最小单位），没设的大类不限。
    var categoryBudgets: [String: Int] {
        didSet { defaults.set(try? JSONEncoder().encode(categoryBudgets), forKey: "categoryBudgets") }
    }
    /// 账户和余额。
    var accounts: [Account] {
        didSet { Store.saveAccounts(accounts) }
    }
    /// 账户用到的汇率，写成 "CNY>JPY"，换了网络也能沿用上次的。
    var fxRates: [String: Double] = (UserDefaults.standard.dictionary(forKey: "fxRates") as? [String: Double]) ?? [:] {
        didSet { defaults.set(fxRates, forKey: "fxRates") }
    }
    var cyber: Bool {
        didSet { defaults.set(cyber, forKey: "cyber") }
    }
    /// 界面语言。改了之后所有读 theme 的页面都会重新画。
    var language: AppLanguage {
        didSet {
            defaults.set(language.rawValue, forKey: "language")
            Lang.current = language
        }
    }
    @ObservationIgnored private let defaults = UserDefaults.standard

    init(container: ModelContainer) {
        language = Lang.current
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
        let savedLedgers = Store.loadLedgers()
        ledgers = savedLedgers
        let savedCurrent = UserDefaults.standard.string(forKey: "currentLedger")
        currentLedger = savedLedgers.contains { $0.id == savedCurrent } ? savedCurrent : nil
        categoryBudgets = UserDefaults.standard.data(forKey: "categoryBudgets").flatMap { try? JSONDecoder().decode([String: Int].self, from: $0) } ?? [:]
        // 「食材」改名叫「食品」，以前设的预算跟过来。
        if let old = categoryBudgets.removeValue(forKey: "食材") { categoryBudgets["食品"] = old }
        defaults.set(code, forKey: "currency")
        loadAll()
        postRecurring()
    }

    /// 顺便读一下 language：几乎每个页面都读 theme，这样换语言时它们会一起刷新。
    var theme: Theme {
        _ = language
        return cyber ? .cyber : .normal
    }

    private func records<T: PersistentModel>(_ type: T.Type) -> [T] {
        (try? context.fetch(FetchDescriptor<T>())) ?? []
    }

    private func receiptRecord(_ id: String) -> ReceiptRecord? {
        var d = FetchDescriptor<ReceiptRecord>(predicate: #Predicate { $0.id == id })
        d.fetchLimit = 1
        return (try? context.fetch(d))?.first
    }

    private func incomeRecord(_ id: String) -> IncomeRecord? {
        var d = FetchDescriptor<IncomeRecord>(predicate: #Predicate { $0.id == id })
        d.fetchLimit = 1
        return (try? context.fetch(d))?.first
    }

    /// 启动时（或写库失败兜底时）全量加载一次；日常增删改只做内存增量同步，避免反复全表解码 JSON。
    private func loadAll() {
        allReceipts = records(ReceiptRecord.self).compactMap(\.value).sorted { $0.date > $1.date }
        incomes = records(IncomeRecord.self).map(\.value).sorted { $0.date > $1.date }
        ignored = Set(records(IgnoredPair.self).map(\.key))
        publishToday()
    }

    private func cacheReceipt(_ r: ReceiptData) {
        if let idx = allReceipts.firstIndex(where: { $0.id == r.id }) {
            let sameDate = allReceipts[idx].date == r.date
            allReceipts[idx] = r
            if !sameDate { allReceipts.sort { $0.date > $1.date } }
        } else {
            let insertAt = allReceipts.firstIndex { $0.date < r.date } ?? allReceipts.endIndex
            allReceipts.insert(r, at: insertAt)
        }
    }

    private func cacheIncome(_ i: IncomeData) {
        if let idx = incomes.firstIndex(where: { $0.id == i.id }) {
            let sameDate = incomes[idx].date == i.date
            incomes[idx] = i
            if !sameDate { incomes.sort { $0.date > $1.date } }
        } else {
            let insertAt = incomes.firstIndex { $0.date < i.date } ?? incomes.endIndex
            incomes.insert(i, at: insertAt)
        }
    }

    private func commit() {
        do { try context.save() } catch {
            // 保存失败就再试一次；若仍失败则从数据库读回真实状态，保证内存与磁盘一致。
            if (try? context.save()) == nil {
                loadAll()
                return
            }
        }
        publishToday()
    }

    private func put(_ r: ReceiptData) {
        if let old = receiptRecord(r.id) { old.update(r) }
        else { context.insert(ReceiptRecord(r)) }
        cacheReceipt(r)
    }

    private func putAll(_ list: [ReceiptData]) {
        guard !list.isEmpty else { return }
        let existing = Dictionary(uniqueKeysWithValues: records(ReceiptRecord.self).map { ($0.id, $0) })
        var byID = Dictionary(uniqueKeysWithValues: allReceipts.map { ($0.id, $0) })
        for r in list {
            if let old = existing[r.id] { old.update(r) }
            else { context.insert(ReceiptRecord(r)) }
            byID[r.id] = r
        }
        allReceipts = byID.values.sorted { $0.date > $1.date }
    }

    private func put(_ i: IncomeData) {
        if let old = incomeRecord(i.id) { old.update(i) }
        else { context.insert(IncomeRecord(i)) }
        cacheIncome(i)
    }

    private func putAll(_ list: [IncomeData]) {
        guard !list.isEmpty else { return }
        let existing = Dictionary(uniqueKeysWithValues: records(IncomeRecord.self).map { ($0.id, $0) })
        var byID = Dictionary(uniqueKeysWithValues: incomes.map { ($0.id, $0) })
        for i in list {
            if let old = existing[i.id] { old.update(i) }
            else { context.insert(IncomeRecord(i)) }
            byID[i.id] = i
        }
        incomes = byID.values.sorted { $0.date > $1.date }
    }

    private func remove(_ ids: Set<String>) {
        guard !ids.isEmpty else { return }
        if ids.count == 1, let id = ids.first {
            if let rec = receiptRecord(id) { context.delete(rec) }
        } else {
            records(ReceiptRecord.self).filter { ids.contains($0.id) }.forEach { context.delete($0) }
        }
        allReceipts.removeAll { ids.contains($0.id) }
    }

    // MARK: - 小票

    @discardableResult
    func save(_ draft: ReceiptData, confirmed: Bool, mergeInto: String? = nil, store: String? = nil, notDuplicateOf: [String] = [], trackPrices: Bool = true, personal: Bool = false, keepLedger: Bool = false) -> ReceiptData {
        var r = draft
        // 新记的小票进当前账本；已经存在的保持原来的账本。自动记的固定支出一律进个人账本。
        // 确认页里用户自己选过账本的（keepLedger），就按选的来。
        if keepLedger { if personal { r.ledger = nil } }
        else if let old = allReceipts.first(where: { $0.id == r.id }) { r.ledger = old.ledger }
        else { r.ledger = personal ? nil : currentLedger }
        let target = allReceipts.first { $0.id == mergeInto }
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
        // 就算这张小票以前被删除过，点保存也要真的存进去：数据库里没查到就再补插一次。
        if receiptRecord(r.id) == nil {
            context.insert(ReceiptRecord(r))
            cacheReceipt(r)
            commit()
        }
        return r
    }

    /// 分类改名或删除（删除时 new 传「其他」）：用到它的商品、固定收支和分类预算一起改。
    func moveCategory(_ old: String, to new: String) {
        var updated: [ReceiptData] = []
        for var r in allReceipts where r.items.contains(where: { $0.category == old }) {
            for i in r.items.indices where r.items[i].category == old { r.items[i].category = new }
            updated.append(r)
        }
        putAll(updated)
        recurring = recurring.map { rule in
            var next = rule
            if !rule.isIncome && rule.category == old { next.category = new }
            return next
        }
        if let budget = categoryBudgets.removeValue(forKey: old), new != "其他" { categoryBudgets[new] = budget }
        commit()
    }

    func deleteReceipts(inLedger id: String) {
        let doomed = allReceipts.filter { $0.ledger == id }
        doomed.flatMap(\.imageRefs).forEach(Images.delete)
        remove(Set(doomed.map(\.id)))
        commit()
    }

    func deleteReceipt(_ id: String) {
        allReceipts.first { $0.id == id }?.imageRefs.forEach(Images.delete)
        remove([id])
        commit()
    }

    func merge(keep: String, remove ids: [String], store: String) {
        guard var r = allReceipts.first(where: { $0.id == keep }) else { return }
        let removed = allReceipts.filter { ids.contains($0.id) && $0.id != keep }
        let previous = r
        if !store.trimmingCharacters(in: .whitespaces).isEmpty { r.store = store }
        r.mergeBackup = MergeBackup(at: Date(), previous: previous, removed: removed)
        remove(Set(removed.map(\.id)))
        put(r)
        commit()
    }

    func undoMerge(_ id: String) {
        guard let current = allReceipts.first(where: { $0.id == id }), let b = current.mergeBackup else { return }
        let restored = [b.previous] + b.removed
        let used = Set(restored.flatMap(\.imageRefs))
        if let image = current.imageUri, !used.contains(image) { Images.delete(image) }
        if !restored.contains(where: { $0.id == id }) { remove([id]) }
        putAll(restored)
        insertIgnored(Duplicates.pairs(restored.map(\.id)))
        commit()
    }

    private func insertIgnored(_ keys: [String]) {
        for k in Set(keys) where !ignored.contains(k) {
            context.insert(IgnoredPair(key: k))
            ignored.insert(k)
        }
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
        if let rec = incomeRecord(id) { context.delete(rec) }
        incomes.removeAll { $0.id == id }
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
        for r in allReceipts { newReceipts.append(try await Convert.receipt(r, from: from, to: to) { try await lookup($0, $1, $2) }) }
        var newIncomes: [IncomeData] = []
        for i in incomes { newIncomes.append(try await Convert.income(i, from: from, to: to) { try await lookup($0, $1, $2) }) }
        let budget = max(1, (Money.major(monthlyBudget, from) * budgetRate).rounded())
        putAll(newReceipts)
        putAll(newIncomes)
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
            // 有自己货币的账户（微信、支付宝）金额不变，只有跟随记账货币的才换算。
            guard a.currency == nil else { return b }
            b.balance = Money.minor((Money.major(a.balance, from) * budgetRate * 100).rounded() / 100, to)
            return b
        }
        ledgers = ledgers.map { l in
            var b = l
            b.budget = Money.minor((Money.major(l.budget, from) * budgetRate).rounded(), to)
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
        allReceipts = []
        incomes = []
        ignored = []
    }

    func clearAll() {
        allReceipts.flatMap(\.imageRefs).forEach(Images.delete)
        ledgers = []
        wipe()
        monthlyIncome = 0
        recurring = []
        categoryBudgets = [:]
        accounts = []
        fxRates = [:]
        CustomCategories.reset()
        let device = Money.device
        currency = device
        monthlyBudget = Money.minor(Double(Money.info(device).budget), device)
        commit()
    }

    // MARK: - 备份（和旧版 JSON 格式通用）

    func exportBackup(includeImages: Bool) throws -> URL {
        var images: [String: String] = [:]
        if includeImages {
            for ref in Set(allReceipts.flatMap(\.imageRefs)) {
                if let data = try? Data(contentsOf: Images.url(ref)) { images[ref] = data.base64EncodedString() }
            }
        }
        let file = BackupFile(
            app: "receipt-lens", schemaVersion: 1, exportedAt: Date(), receipts: allReceipts, incomes: incomes,
            settings: .init(monthlyBudget: monthlyBudget, monthlyIncome: monthlyIncome > 0 ? monthlyIncome : nil, accent: "green", currency: currency),
            ignoredDuplicates: Array(ignored), images: images, ledgers: ledgers,
            recurring: recurring, categoryBudgets: categoryBudgets, accounts: accounts,
            customCategories: CustomCategories.all, categoryIcons: CustomCategories.icons,
            hiddenCategories: CustomCategories.hidden.sorted())
        let url = URL.temporaryDirectory.appending(path: "backup_\(Date().formatted(.verbatim("\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits)_\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased))\(minute: .twoDigits)", locale: .init(identifier: "en_US_POSIX"), timeZone: .current, calendar: .current)))\(includeImages ? "_images" : "").json")
        try BackupFile.encoder.encode(file).write(to: url)
        return url
    }

    func importBackup(_ file: BackupFile, replace: Bool) throws -> (receipts: Int, incomes: Int) {
        let incoming = file.settings?.currency ?? "JPY"
        let hasData = !allReceipts.isEmpty || !incomes.isEmpty
        if !replace && hasData && incoming != currency {
            throw AppError("备份是\(Money.name(incoming))记的账，和现在的货币不同，不能合并。可以选「覆盖现有数据」。")
        }
        for (ref, base64) in file.images ?? [:] {
            if let data = Data(base64Encoded: base64) { try? data.write(to: Images.url(ref)) }
        }
        if replace { wipe(); try context.save() }
        if replace || !hasData {
            currency = incoming
            if replace, let budget = file.settings?.monthlyBudget { monthlyBudget = max(1, budget) }
        }
        if replace {
            monthlyIncome = max(0, file.settings?.monthlyIncome ?? 0)
        } else if monthlyIncome == 0, let inc = file.settings?.monthlyIncome, inc > 0 {
            monthlyIncome = inc
        }
        CustomCategories.restore(categories: file.customCategories, icons: file.categoryIcons,
                                 hidden: file.hiddenCategories, replace: replace || !hasData)
        // 固定收支、账户、分类预算：覆盖时整个换掉，合并时只补现在没有的。
        if replace {
            recurring = file.recurring ?? []
            accounts = file.accounts ?? []
            categoryBudgets = file.categoryBudgets ?? [:]
        } else {
            recurring += (file.recurring ?? []).filter { r in !recurring.contains { $0.id == r.id } }
            accounts += (file.accounts ?? []).filter { a in !accounts.contains { $0.name == a.name } }
            categoryBudgets.merge(file.categoryBudgets ?? [:]) { mine, _ in mine }
        }
        if let old = categoryBudgets.removeValue(forKey: "食材") { categoryBudgets["食品"] = old }
        // 备份里的账本合并进来，没有对应账本的小票就退回个人账本。
        for ledger in file.ledgers ?? [] where !ledgers.contains(where: { $0.id == ledger.id }) { ledgers.append(ledger) }
        let haveReceipts = Set(allReceipts.map(\.id)), haveIncomes = Set(incomes.map(\.id))
        let newReceipts = file.receipts.filter { !haveReceipts.contains($0.id) }
        let newIncomes = (file.incomes ?? []).filter { !haveIncomes.contains($0.id) && $0.amount > 0 }
        var prepared: [ReceiptData] = []
        for var r in newReceipts {
            if let l = r.ledger, !ledgers.contains(where: { $0.id == l }) { r.ledger = nil }
            r.imageUri = r.imageUri.flatMap { Images.load($0) == nil ? nil : ($0 as NSString).lastPathComponent }
            for item in r.items where item.category != "其他" { _ = CustomCategories.add(item.category) }
            prepared.append(r)
        }
        putAll(prepared)
        putAll(newIncomes)
        insertIgnored(file.ignoredDuplicates ?? [])
        commit()
        return (newReceipts.count, newIncomes.count)
    }
}

struct BackupFile: Codable {
    struct Settings: Codable {
        var monthlyBudget: Int
        var monthlyIncome: Int?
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
    var ledgers: [Ledger]?
    var recurring: [RecurringRule]?
    var categoryBudgets: [String: Int]?
    var accounts: [Account]?
    var customCategories: [String]?
    var categoryIcons: [String: String]?
    var hiddenCategories: [String]?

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
