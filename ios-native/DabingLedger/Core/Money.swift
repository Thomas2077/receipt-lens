import Foundation

struct CurrencyInfo {
    let code: String
    /// 按当前界面语言写出的币种名（日元 / Japanese Yen / 日本円）。
    var name: String { Lang.current.locale.localizedString(forCurrencyCode: code) ?? code }
    let symbol: String
    let decimals: Int
    let budget: Int
    var factor: Double { pow(10, Double(decimals)) }
}

enum Money {
    static let all: [CurrencyInfo] = [
        .init(code: "JPY", symbol: "¥", decimals: 0, budget: 60000),
        .init(code: "CNY", symbol: "¥", decimals: 2, budget: 3000),
        .init(code: "USD", symbol: "$", decimals: 2, budget: 400),
        .init(code: "EUR", symbol: "€", decimals: 2, budget: 400),
        .init(code: "GBP", symbol: "£", decimals: 2, budget: 300),
        .init(code: "HKD", symbol: "HK$", decimals: 2, budget: 3000),
        .init(code: "KRW", symbol: "₩", decimals: 0, budget: 500000),
        .init(code: "SGD", symbol: "S$", decimals: 2, budget: 500),
        .init(code: "AUD", symbol: "A$", decimals: 2, budget: 600),
        .init(code: "CAD", symbol: "C$", decimals: 2, budget: 500),
        .init(code: "CHF", symbol: "CHF ", decimals: 2, budget: 400),
        .init(code: "THB", symbol: "฿", decimals: 2, budget: 12000),
    ]

    /// 记账货币，由设置同步。
    static var home = "JPY"
    static func info(_ code: String) -> CurrencyInfo { all.first { $0.code == code } ?? all[0] }
    static var homeInfo: CurrencyInfo { info(home) }
    static func name(_ code: String) -> String { all.first { $0.code == code }?.name ?? code }

    static var device: String {
        let code = Locale.current.currency?.identifier ?? "JPY"
        return all.contains { $0.code == code } ? code : "JPY"
    }

    static func minor(_ major: Double, _ code: String = home) -> Int {
        let v = (major * info(code).factor).rounded()
        return v.isFinite && abs(v) < 1e15 ? Int(v) : 0
    }
    static func major(_ minor: Int, _ code: String = home) -> Double { Double(minor) / info(code).factor }

    static func input(_ minor: Int) -> String { plain(major(minor)) }
    static func plain(_ v: Double) -> String {
        v == v.rounded() && abs(v) < 1e15 ? String(Int(v)) : String(v)
    }

    static func parse(_ s: String) -> Int {
        var t = s
        if homeInfo.decimals == 0 {
            // 日元没有小数，但输入 6730.52 时按四舍五入记 6731，不能把小数点吞掉。
            t = t.filter { $0.isNumber || $0 == "." }
        } else {
            if let r = t.range(of: ",\\d{1,2}$", options: .regularExpression) {
                t.replaceSubrange(r, with: "." + t[r].dropFirst())
            }
            t = t.filter { $0.isNumber || $0 == "." }
        }
        return minor(Double(t) ?? 0)
    }

    static func format(_ value: Int, code: String = home) -> String {
        let currency = info(code)
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_US")
        f.numberStyle = .decimal
        f.minimumFractionDigits = currency.decimals
        f.maximumFractionDigits = currency.decimals
        let text = f.string(from: NSNumber(value: major(abs(value), code))) ?? "0"
        return (value < 0 ? "-" : "") + currency.symbol + text
    }

    /// 日历格子用的短金额。
    static func compact(_ value: Int) -> String {
        let n = abs(major(value)).rounded()
        if n < 10000 { return Int(n).formatted() }
        if Lang.current.resolved == .en {
            let k = n / 1000
            return (k < 100 ? String(format: "%.1f", k) : String(Int(k.rounded()))) + "K"
        }
        let wan = n / 10000
        return (wan < 100 ? String(format: "%.1f", wan) : String(Int(wan.rounded()))) + "万"
    }
}

func percent(_ rate: Double) -> String {
    let p = Int((rate * 100).rounded())
    return "\(p >= 0 ? "+" : "")\(p)%"
}

enum Fmt {
    private static func make(_ pattern: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Lang.current.locale
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = pattern
        return f
    }
    /// 按当前语言的习惯排列（中文 12月、英文 Dec、日文 12月）。
    private static func localized(_ template: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Lang.current.locale
        f.calendar = Calendar(identifier: .gregorian)
        f.setLocalizedDateFormatFromTemplate(template)
        return f
    }
    static func monthDay(_ d: Date) -> String { make("MM/dd").string(from: d) }
    static func full(_ d: Date) -> String { make("yyyy/MM/dd HH:mm").string(from: d) }
    static func fullSec(_ d: Date) -> String { make("yyyy/MM/dd HH:mm:ss").string(from: d) }
    static func day(_ d: Date) -> String { make("yyyy-MM-dd").string(from: d) }
    static func yearMonth(_ d: Date) -> String { localized("yMMMM").string(from: d) }
    static func month(_ d: Date) -> String { localized("MMM").string(from: d) }
    static func dayHeader(_ d: Date) -> String { localized("MMMdEEEE").string(from: d) }

    /// 读「2026-12-01 18:42:05」这类写法；没有时间按中午。
    static func parse(_ s: String) -> Date? {
        let pattern = /(\d{4})\D+(\d{1,2})\D+(\d{1,2})(?:\D+(\d{1,2}):(\d{2})(?::(\d{2}))?)?/
        guard let m = s.firstMatch(of: pattern) else { return nil }
        var c = DateComponents()
        c.year = Int(m.1)
        c.month = Int(m.2)
        c.day = Int(m.3)
        c.hour = m.4.flatMap { Int($0) } ?? 12
        c.minute = m.5.flatMap { Int($0) } ?? 0
        c.second = m.6.flatMap { Int($0) } ?? 0
        let cal = Calendar.current
        guard let d = cal.date(from: c), cal.component(.month, from: d) == c.month else { return nil }
        return d
    }
}

extension Date {
    var startOfMonth: Date { Calendar.current.dateInterval(of: .month, for: self)!.start }
    func addingMonths(_ n: Int) -> Date { Calendar.current.date(byAdding: .month, value: n, to: startOfMonth)! }
    func sameMonth(_ other: Date) -> Bool { Calendar.current.isDate(self, equalTo: other, toGranularity: .month) }
    var dayNumber: Int { Calendar.current.component(.day, from: self) }
    var monthNumber: Int { Calendar.current.component(.month, from: self) }
    var yearNumber: Int { Calendar.current.component(.year, from: self) }
}

/// 欧洲央行参考汇率。只发送币种和日期。
enum Rates {
    static func fetch(from: String, to: String, date: Date? = nil) async -> Double? {
        await fetchDated(from: from, to: to, date: date)?.rate
    }

    /// 同时返回牌价实际是哪一天的（周末、节假日会沿用之前的）。
    static func fetchDated(from: String, to: String, date: Date? = nil) async -> (rate: Double, day: String)? {
        if from == to { return (1, Fmt.day(date ?? Date())) }
        guard from.range(of: "^[A-Z]{3}$", options: .regularExpression) != nil else { return nil }
        let day = date.map { $0 < Date() ? Fmt.day($0) : "latest" } ?? "latest"
        guard let url = URL(string: "https://api.frankfurter.dev/v1/\(day)?base=\(from)&symbols=\(to)") else { return nil }
        struct Response: Decodable { let date: String; let rates: [String: Double] }
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let body = try? JSONDecoder().decode(Response.self, from: data),
              let rate = body.rates[to], rate > 0
        else { return nil }
        return (rate, body.date)
    }
}

struct AppError: LocalizedError {
    let message: String
    /// 写中文字面量就行，会按当前界面语言翻译。
    init(_ message: LocalizedStringResource) { self.message = T(message) }
    var errorDescription: String? { message }
}

// MARK: - 切换记账货币

/// 永远从原币金额换算，用过的汇率记下来，来回切换不累积误差。
enum Convert {
    typealias Lookup = (String, String, Date) async throws -> Double

    private static func original(_ value: Int, _ orig: Double?, _ rate: Double, _ from: String) -> Double {
        if let orig, abs(Money.minor(orig * rate, from) - value) <= 1 { return orig }
        return (Money.major(value, from) / rate * 100).rounded() / 100
    }

    static func apply(_ r: ReceiptData, from: String, to: String, code: String, rate: Double) -> ReceiptData {
        var next = r
        let old = r.fx?.rate ?? 1
        next.items = r.items.map { item in
            var i = item
            let o = original(i.price, i.origPrice, old, from)
            i.origPrice = o
            i.price = Money.minor(o * rate, to)
            return i
        }
        if r.tax != 0 { next.tax = Money.minor(original(r.tax, nil, old, from) * rate, to) }
        let origTotal = r.printedTotal != 0 ? original(r.printedTotal, r.origTotal, old, from) : nil
        if r.printedTotal == 0 {
            next.printedTotal = 0
        } else if r.printedTotal == r.total {
            next.printedTotal = next.total
        } else {
            next.printedTotal = Money.minor((origTotal ?? 0) * rate, to)
        }
        next.origTotal = origTotal
        var rates = r.fx?.rates ?? [:]
        if let fx = r.fx { rates[from] = fx.rate }
        rates[to] = rate
        next.fx = Fx(code: code, rate: rate, rates: rates)
        return next
    }

    static func receipt(_ r: ReceiptData, from: String, to: String, lookup: Lookup) async throws -> ReceiptData {
        let code = r.fx?.code ?? from
        var rate = 1.0
        if code != to {
            if let known = r.fx?.rates?[to] { rate = known } else { rate = try await lookup(code, to, r.date) }
        }
        var next = apply(r, from: from, to: to, code: code, rate: rate)
        if let b = r.mergeBackup {
            var removed: [ReceiptData] = []
            for x in b.removed { removed.append(try await receipt(x, from: from, to: to, lookup: lookup)) }
            next.mergeBackup = MergeBackup(at: b.at, previous: try await receipt(b.previous, from: from, to: to, lookup: lookup), removed: removed)
        }
        return next
    }

    static func income(_ i: IncomeData, from: String, to: String, lookup: Lookup) async throws -> IncomeData {
        let code = i.orig?.code ?? from
        let old = i.orig?.rate ?? 1
        let amount = original(i.amount, i.orig?.amount, old, from)
        var rate = 1.0
        if code != to {
            if let known = i.orig?.rates?[to] { rate = known } else { rate = try await lookup(code, to, i.date) }
        }
        var rates = i.orig?.rates ?? [:]
        rates[from] = old
        rates[to] = rate
        var next = i
        next.amount = Money.minor(amount * rate, to)
        next.orig = OrigAmount(code: code, rate: rate, rates: rates, amount: amount)
        return next
    }
}
