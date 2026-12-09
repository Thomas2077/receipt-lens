import SwiftUI
import WidgetKit

/// 桌面小组件和锁屏小组件：看今天花了多少，点一下直接记账。
struct Entry: TimelineEntry {
    let date: Date
    var count = 0
    var amount = "0"
}

struct Provider: TimelineProvider {
    private func current() -> Entry {
        let shared = UserDefaults(suiteName: "group.com.receiptlens.app.cc34ce.native")
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        // 隔天还没打开 App 时，不显示昨天的数字。
        guard shared?.string(forKey: "todayDay") == formatter.string(from: Date()) else { return Entry(date: Date()) }
        return Entry(date: Date(), count: shared?.integer(forKey: "todayCount") ?? 0, amount: shared?.string(forKey: "todayAmount") ?? "0")
    }

    func placeholder(in context: Context) -> Entry { Entry(date: Date(), count: 3, amount: "¥1,280") }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(current()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let tomorrow = Calendar.current.startOfDay(for: Date()).addingTimeInterval(86_400)
        completion(Timeline(entries: [current()], policy: .after(tomorrow)))
    }
}

private let cream = Color(red: 1, green: 0.96, blue: 0.88)
private let brown = Color(red: 0.36, green: 0.24, blue: 0.16)
private let orange = Color(red: 0.95, green: 0.55, blue: 0.2)

struct WidgetView: View {
    @Environment(\.widgetFamily) private var family
    var entry: Entry

    var body: some View {
        switch family {
        case .accessoryCircular:
            Image(systemName: "mic.fill").font(.system(size: 26, weight: .semibold))
                .widgetURL(URL(string: "dabing://voice"))
        case .accessoryRectangular:
            HStack(spacing: 8) {
                Image(systemName: "pawprint.fill").font(.title2)
                VStack(alignment: .leading) {
                    Text("今天 \(entry.count) 笔").font(.headline)
                    Text(entry.amount).font(.caption)
                }
            }
            .widgetURL(URL(string: "dabing://manual"))
        case .systemMedium:
            VStack(spacing: 10) {
                today.frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 10) {
                    tile("pencil", "记一笔", "dabing://manual", filled: true)
                    tile("mic.fill", "说一句", "dabing://voice", filled: false)
                    tile("camera.viewfinder", "扫小票", "dabing://scan", filled: false)
                }
            }
        default:
            VStack(alignment: .leading, spacing: 4) {
                Label("今天", systemImage: "pawprint.fill").font(.system(size: 13, weight: .bold))
                Text(entry.amount).font(.system(size: 26, weight: .black)).minimumScaleFactor(0.5).lineLimit(1)
                Text("\(entry.count) 笔").font(.system(size: 14, weight: .bold))
                Spacer(minLength: 0)
                Text("点一下记一笔").font(.system(size: 11))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .widgetURL(URL(string: "dabing://manual"))
        }
    }

    private var today: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("今天").font(.system(size: 13, weight: .bold))
            Text(entry.amount).font(.system(size: 22, weight: .black)).minimumScaleFactor(0.6).lineLimit(1)
            Text("\(entry.count) 笔").font(.system(size: 14, weight: .bold))
        }
        .foregroundStyle(.white)
    }

    private func tile(_ icon: String, _ title: LocalizedStringKey, _ url: String, filled: Bool) -> some View {
        Link(destination: URL(string: url)!) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 24))
                Text(title).font(.system(size: 14, weight: .black))
            }
            .foregroundStyle(filled ? orange : brown)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(cream, in: .rect(cornerRadius: 14))
        }
    }
}

struct DabingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DabingWidget", provider: Provider()) { entry in
            WidgetView(entry: entry).containerBackground(for: .widget) { orange }
        }
        .configurationDisplayName("大饼记账")
        .description("看今天花了多少，一点就记账。")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

@main struct DabingWidgetBundle: WidgetBundle {
    var body: some Widget { DabingWidget() }
}
