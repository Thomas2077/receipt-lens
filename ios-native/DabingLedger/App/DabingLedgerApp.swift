import SwiftData
import SwiftUI

@main struct DabingLedgerApp: App {
    @State private var store: Store

    init() {
        Theme.registerFonts()
        // 打不开数据库时宁可停下，也不要悄悄用空库覆盖。
        let container = try! ModelContainer(for: ReceiptRecord.self, IncomeRecord.self, IgnoredPair.self)
        _store = State(initialValue: Store(container: container))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(Inbox.shared)
                .environment(\.locale, Locale(identifier: "zh_CN"))
                .tint(store.theme.accent)
                .preferredColorScheme(store.cyber ? .dark : .light)
        }
    }
}

enum Route: Hashable {
    case receipt(String), calendar(Date), stats(Date), settings, duplicates
}

/// 全屏流程：拍小票 / 上传截图 / 确认页。
enum Flow: Identifiable {
    case scan
    case screenshots(Data?)
    case confirm(Draft)
    case batch([BillParser.Entry], rates: [String: Double])
    var id: String {
        switch self {
        case .scan: "scan"
        case .screenshots(let d): "shots-\(d?.count ?? 0)"
        case .confirm(let d): "confirm-\(d.receipt.id)"
        case .batch(let e, _): "batch-\(e.count)"
        }
    }
}

/// 确认页要的草稿。
struct Draft {
    var receipt: ReceiptData
    var isEdit = false
    var photos: [UIImage] = []
    /// 确认保存时才写进 Documents。
    var newImage: Data?
}

struct RootView: View {
    @Environment(Store.self) private var store
    @Environment(Inbox.self) private var inbox
    @State private var tab = 0
    @State private var path: [Route] = []
    @State private var flow: Flow?
    @State private var chatting = false
    @State private var showMore = false
    @Environment(\.scenePhase) private var scenePhase

    /// 「更多」弹出的小菜单：原来首页右上角的三个入口。
    private var moreMenu: some View {
        let theme = store.theme
        let entries: [(String, String, () -> Void)] = [
            ("日历", "calendar", { path = [.calendar(Date().startOfMonth)] }),
            ("统计", "chart.pie", { path = [.stats(Date().startOfMonth)] }),
        ]
        return VStack(spacing: 0) {
            ForEach(entries.indices, id: \.self) { i in
                Button {
                    showMore = false
                    entries[i].2()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: entries[i].1).frame(width: 22)
                        Text(entries[i].0)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .foregroundStyle(theme.text)
                }
                if i < entries.count - 1 { Divider().overlay(theme.divider) }
            }
        }
        .frame(width: 150)
        .background(theme.card, in: .rect(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.divider))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        .padding(.trailing, 12)
        .padding(.bottom, 64)
        .transition(.scale(scale: 0.8, anchor: .bottomTrailing).combined(with: .opacity))
    }

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                Group {
                    switch tab {
                    case 0: HomeView(path: $path, showAll: { tab = 2 })
                    case 1: PricesView()
                    default: DetailsView(path: $path)
                    }
                }
                .frame(maxHeight: .infinity)
                bottomBar
            }
            .background(store.theme.background.ignoresSafeArea())
            .overlay {
                if showMore {
                    ZStack(alignment: .bottomTrailing) {
                        Color.black.opacity(0.001).ignoresSafeArea().onTapGesture { showMore = false }
                        moreMenu
                    }
                }
            }
            .animation(.spring(response: 0.3, dampingFraction: 0.75), value: showMore)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .receipt(let id): ReceiptDetailView(id: id) { flow = .confirm($0) }
                case .calendar(let month): CalendarView(month: month, path: $path)
                case .stats(let month): StatsView(month: month, path: $path)
                case .settings: SettingsView(path: $path)
                case .duplicates: DuplicatesView(path: $path)
                }
            }
        }
        .foregroundStyle(store.theme.text)
        .neonGrid()
        .fullScreenCover(item: $flow) { current in
            NavigationStack {
                switch current {
                case .scan: ScanView(flow: $flow) { flow = nil; path = [.settings] }
                case .screenshots(let shot): ScreenshotsView(flow: $flow, shot: shot)
                case .batch(let entries, let rates):
                    BatchView(entries: entries, manualRates: rates, close: { flow = nil }) {
                        flow = nil
                        // 到明细里看刚记下的几笔。
                        path = []
                        tab = 2
                    }
                case .confirm(let draft):
                    // 新小票默认记进正在看的账本；打开已有的小票则保持它原来的账本。
                    ConfirmView(draft: {
                        var d = draft
                        if !d.isEdit { d.receipt.ledger = store.currentLedger }
                        return d
                    }(), retake: { flow = .scan }) { saved in
                        flow = nil
                        // 保存后打开详情，让人看到确实存好了。
                        if let saved, !draft.isEdit { path = [.receipt(saved)] }
                    }
                }
            }
            .id(current.id)
            .foregroundStyle(store.theme.text)
            .neonGrid()
        }
        .onOpenURL { url in
            // 小组件和锁屏入口：dabing://scan 直接拍小票，dabing://chat 跟大饼聊。
            switch url.host {
            case "scan": chatting = false; path = []; flow = .scan
            case "chat": flow = nil; chatting = true
            case "voice": flow = nil; inbox.voice = true; chatting = true
            case "manual": chatting = false; path = []; flow = .confirm(Draft(receipt: ReceiptData()))
            default: break
            }
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active {
                store.postRecurring()
                store.autoBackup()
            }
        }
        .sheet(isPresented: $chatting) { NavigationStack { AssistantView() }.neonGrid() }
        .onChange(of: inbox.say) {
            if inbox.say != nil { flow = nil; chatting = true }
        }
        .onChange(of: inbox.shot, initial: true) {
            guard let shot = inbox.shot else { return }
            inbox.shot = nil
            chatting = false
            flow = .screenshots(shot)
        }
    }

    private var bottomBar: some View {
        HStack {
            HStack {
                item("首页", "house", tab == 0) { tab = 0 }
                item("价格", "chart.line.uptrend.xyaxis", tab == 1) { tab = 1 }
            }
            .frame(maxWidth: .infinity)
            Button { flow = .scan } label: {
                VStack(spacing: 2) {
                    ScanMark(color: store.cyber ? store.theme.background : .white)
                    Text("扫小票").font(store.cyber ? Theme.pixel(12) : .system(size: 10, weight: .bold))
                }
                .foregroundStyle(store.cyber ? store.theme.background : .white)
                .frame(width: 64, height: 64)
                .background(store.cyber
                    ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xFF3DA8), Color(hex: 0x22E6F2)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    : AnyShapeStyle(store.theme.warning), in: .circle)
                .overlay(Circle().stroke(store.cyber ? store.theme.accent : .clear, lineWidth: 2))
                .shadow(color: (store.cyber ? Color(hex: 0xFF3DA8) : store.theme.warning).opacity(0.4), radius: 10, y: store.cyber ? 0 : 6)
            }
            .offset(y: -20)
            .padding(.bottom, -20)
            HStack {
                item("统计", "chart.pie", showMore) { showMore.toggle() }
                item("明细", "list.bullet", tab == 2) { tab = 2 }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.top, 6)
        // 分隔线放在背景层，不能压在扫小票按钮上。
        .background(alignment: .top) { Rectangle().fill(store.theme.divider).frame(height: 1) }
        .background(store.theme.card.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .topLeading) { PeekCat { chatting = true }.offset(x: 18, y: -45) }
        .zIndex(1)
    }

    private func item(_ title: String, _ icon: String, _ selected: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                if store.cyber {
                    PixelShape(rows: title == "首页" ? Pixel.home : title == "明细" ? Pixel.list : title == "价格" ? Pixel.bars : title == "统计" ? Pixel.pie : Pixel.chat)
                        .frame(width: 22, height: 22)
                } else if selected && title == "首页" {
                    Paw(size: 22, color: store.theme.accent)
                } else {
                    Image(systemName: icon).font(.system(size: 20)).frame(height: 22)
                }
                Text(title).font(store.cyber ? Theme.pixel(12) : .system(size: 11, weight: selected ? .bold : .regular))
            }
            .foregroundStyle(selected ? store.theme.accent : store.theme.secondary)
            .frame(maxWidth: .infinity, minHeight: 44)
        }
    }
}
