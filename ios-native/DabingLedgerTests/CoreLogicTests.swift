import Foundation
import SwiftData
import XCTest
@testable import DabingLedger

final class CoreLogicTests: XCTestCase {
    private let defaultsKeys = [
        "currency", "monthlyBudget", "monthlyIncome", "cyber", "language",
        "recurringRules", "accounts", "ledgers", "currentLedger",
        "categoryBudgets", "fxRates", "customCategories", "hiddenCategories", "categoryIcons",
    ]
    private var savedDefaults: [String: Any] = [:]
    private var savedHome = "JPY"
    private var savedLang: AppLanguage = .system

    override func setUp() {
        super.setUp()
        savedHome = Money.home
        savedLang = Lang.current
        savedDefaults = [:]
        for k in defaultsKeys {
            if let v = UserDefaults.standard.object(forKey: k) { savedDefaults[k] = v }
        }
    }

    override func tearDown() {
        for k in defaultsKeys {
            if let v = savedDefaults[k] { UserDefaults.standard.set(v, forKey: k) }
            else { UserDefaults.standard.removeObject(forKey: k) }
        }
        Money.home = savedHome
        Lang.current = savedLang
        super.tearDown()
    }

    // MARK: - 消费税

    func testTaxCalculationForTaxExcludedAndIncludedReceipts() {
        let items = [
            ReceiptItem(originalName: "牛乳", translatedName: "牛奶", category: "食品", price: 200),
            ReceiptItem(originalName: "食パン", translatedName: "面包", category: "食品", price: 150),
        ]
        // 商品合计 350，印的合计 378，税额 28 -> 应单独记税 28
        XCTAssertEqual(Tax.amount(items, printedTotal: 378, tax: 28, included: true), 28)
        // 商品合计已经等于印的合计 -> 含税价，不再重复记税
        XCTAssertEqual(Tax.amount(items, printedTotal: 350, tax: 28, included: false), 0)
        // 税行识别
        XCTAssertTrue(Tax.isTaxLine("外税 8%"))
        XCTAssertTrue(Tax.isTaxLine("(消費税等)"))
        XCTAssertFalse(Tax.isTaxLine("税込合計"))
    }

    // MARK: - 账单截图解析

    func testBillParserPayPayDeduplicationAndPointSkip() throws {
        let now = try XCTUnwrap(Fmt.parse("2026-12-10 12:00:00"))
        let shot1 = [
            "取引履歴",
            "セブン-イレブン  680円 >",
            "2026年12月8日 19時20分",
            "付与予定  3pt",
            "2026年12月9日 00時00分",
            "チャージ  5,000円",
            "2026年12月7日 10時00分",
        ]
        let shot2 = [
            "PayPay残高",
            "セブン-イレブン  680円 >",
            "2026年12月8日 19時20分",
            "マクドナルド  820円 >",
            "2026年12月6日 12時15分",
        ]
        let entries = try XCTUnwrap(BillParser.parse([shot1, shot2], now: now))
        XCTAssertEqual(entries.count, 2)
        XCTAssertEqual(entries[0].name, "セブン-イレブン")
        XCTAssertEqual(entries[0].amount, 680)
        XCTAssertEqual(entries[1].name, "マクドナルド")
        XCTAssertEqual(entries[1].category, "外食")
    }

    func testBillParserAlipayRefundCancellation() throws {
        let now = try XCTUnwrap(Fmt.parse("2026-12-10 12:00:00"))
        let shot = [
            "收支分析",
            "淘宝-退款  +39.90",
            "12-05 15:10",
            "淘宝网店  -39.90",
            "已全额退款",
            "12-05 14:00",
            "滴滴出行  -18.50",
            "交通出行",
            "12-04 09:30",
        ]
        let entries = try XCTUnwrap(BillParser.parse([shot], now: now))
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries[0].name, "滴滴出行")
        XCTAssertEqual(entries[0].amount, 18.5)
        XCTAssertEqual(entries[0].category, "交通")
    }

    // MARK: - 金额与多币种往返换算

    func testMoneyParseAndRoundTripCurrencyConversion() async throws {
        Money.home = "JPY"
        XCTAssertEqual(Money.parse("¥6,730.52"), 6731)
        Money.home = "CNY"
        XCTAssertEqual(Money.parse("12,50"), 1250)

        Money.home = "JPY"
        var r = ReceiptData()
        r.store = "ライフ"
        r.date = Date(timeIntervalSince1970: 1_765_000_000)
        r.items = [ReceiptItem(originalName: "牛乳", translatedName: "牛奶", category: "食品", price: 218)]
        r.tax = 17
        r.printedTotal = 235

        let toCNY = try await Convert.receipt(r, from: "JPY", to: "CNY") { _, _, _ in 0.048 }
        XCTAssertEqual(toCNY.fx?.code, "JPY")
        XCTAssertEqual(toCNY.items[0].price, Money.minor(218 * 0.048, "CNY"))

        let backToJPY = try await Convert.receipt(toCNY, from: "CNY", to: "JPY") { _, _, _ in
            XCTFail("原币种就是日元，不应再次查汇率")
            return 1
        }
        XCTAssertEqual(backToJPY.items[0].price, 218)
        XCTAssertEqual(backToJPY.tax, 17)
        XCTAssertEqual(backToJPY.total, 235)
    }

    // MARK: - 重复检测

    func testDuplicatesGroupingAndIgnore() {
        let t = Date(timeIntervalSince1970: 1_765_100_000)
        var a = ReceiptData(); a.id = "a"; a.date = t; a.items = [ReceiptItem(originalName: "水", translatedName: "水", price: 120)]
        var b = ReceiptData(); b.id = "b"; b.date = t.addingTimeInterval(0.4); b.items = [ReceiptItem(originalName: "天然水", translatedName: "矿泉水", price: 120)]
        var c = ReceiptData(); c.id = "c"; c.date = t.addingTimeInterval(60); c.items = [ReceiptItem(originalName: "水", translatedName: "水", price: 120)]

        XCTAssertEqual(Duplicates.groups([a, b, c], ignored: []).count, 1)
        XCTAssertTrue(Duplicates.groups([a, b, c], ignored: [Duplicates.pairKey("a", "b")]).isEmpty)
    }

    // MARK: - Store 增量持久化、合并撤销与备份恢复（含自定义分类与月收入）

    @MainActor
    func testStoreIncrementalCRUDMergeUndoAndBackupRoundTrip() throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: ReceiptRecord.self, IncomeRecord.self, IgnoredPair.self, configurations: config)
        CustomCategories.reset()

        let store = Store(container: container)
        store.currency = "JPY"
        store.monthlyBudget = 80_000
        store.monthlyIncome = 320_000

        XCTAssertEqual(CustomCategories.add("宠物"), "宠物")
        CustomCategories.setIcon("鱼", for: "宠物")
        CustomCategories.hidden = ["服装"]

        let t = Date(timeIntervalSince1970: 1_765_200_000)
        var r1 = ReceiptData()
        r1.id = "r1"
        r1.store = "イオン"
        r1.date = t
        r1.items = [ReceiptItem(originalName: "猫砂", translatedName: "猫砂", category: "宠物", price: 980)]
        store.save(r1, confirmed: true)

        var r2 = ReceiptData()
        r2.id = "r2"
        r2.store = "AEON"
        r2.date = t
        r2.items = [ReceiptItem(originalName: "猫砂", translatedName: "猫砂", category: "宠物", price: 980)]
        store.save(r2, confirmed: true)
        XCTAssertEqual(store.allReceipts.count, 2)

        // 合并与无损撤销
        store.merge(keep: "r1", remove: ["r2"], store: "イオン")
        XCTAssertEqual(store.allReceipts.count, 1)
        store.undoMerge("r1")
        XCTAssertEqual(store.allReceipts.count, 2)
        XCTAssertTrue(store.ignored.contains(Duplicates.pairKey("r1", "r2")))

        // 导出备份 -> 清空（包括自定义分类和月收入）-> 从备份完整恢复
        let backupURL = try store.exportBackup(includeImages: false)
        defer { try? FileManager.default.removeItem(at: backupURL) }
        let parsed = try BackupFile.parse(Data(contentsOf: backupURL))

        store.clearAll()
        XCTAssertTrue(store.allReceipts.isEmpty)
        XCTAssertEqual(store.monthlyIncome, 0)
        XCTAssertTrue(CustomCategories.all.isEmpty)
        XCTAssertTrue(CustomCategories.icons.isEmpty)
        XCTAssertTrue(CustomCategories.hidden.isEmpty)

        let restored = try store.importBackup(parsed, replace: true)
        XCTAssertEqual(restored.receipts, 2)
        XCTAssertEqual(store.monthlyIncome, 320_000)
        XCTAssertEqual(CustomCategories.all, ["宠物"])
        XCTAssertEqual(CustomCategories.icons["宠物"], "鱼")
        XCTAssertEqual(CustomCategories.hidden, ["服装"])
    }
}
