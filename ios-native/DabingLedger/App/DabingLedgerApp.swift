import SwiftData
import SwiftUI

@main struct DabingLedgerApp: App {
    @State private var store: Store?
    @State private var startupError: String?

    init() {
        Theme.registerFonts()
        // 打不开数据库时停在恢复提示页，也不要悄悄用空库覆盖。
        do {
            let container = try ModelContainer(for: ReceiptRecord.self, IncomeRecord.self, IgnoredPair.self)
            _store = State(initialValue: Store(container: container))
            _startupError = State(initialValue: nil)
        } catch {
            _store = State(initialValue: nil)
            _startupError = State(initialValue: error.localizedDescription)
        }
    }

    var body: some Scene {
        WindowGroup {
            if let store {
                RootView()
                    .environment(store)
                    .environment(Inbox.shared)
                    .environment(\.locale, store.language.locale)
                    .tint(store.theme.accent)
                    .preferredColorScheme(store.cyber ? .dark : .light)
            } else {
                DatabaseErrorView(detail: startupError) {
                    do {
                        let container = try ModelContainer(for: ReceiptRecord.self, IncomeRecord.self, IgnoredPair.self)
                        store = Store(container: container)
                        startupError = nil
                    } catch {
                        startupError = error.localizedDescription
                    }
                }
                .environment(\.locale, Lang.current.locale)
            }
        }
    }
}

private struct DatabaseErrorView: View {
    let detail: String?
    let retry: () -> Void

    var body: some View {
        let cyber = UserDefaults.standard.bool(forKey: "cyber")
        let theme: Theme = cyber ? .cyber : .normal
        VStack(spacing: 16) {
            Image(systemName: "externaldrive.badge.exclamationmark")
                .font(.system(size: 44))
                .foregroundStyle(theme.warning)
            Text("账本暂时打不开")
                .font(.title3.bold())
            Text("可能是手机存储空间不足。为保护已有账目，App 没有新建空账本；原有的自动备份仍在「文件」App →「大饼记账」→「自动备份」里。清理空间后点重试。")
                .font(.subheadline)
                .foregroundStyle(theme.secondary)
                .multilineTextAlignment(.center)
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(theme.secondary)
                    .multilineTextAlignment(.center)
            }
            Button("重试", action: retry)
                .buttonStyle(.borderedProminent)
                .tint(theme.accent)
                .padding(.top, 8)
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(theme.text)
        .background(theme.background.ignoresSafeArea())
        .preferredColorScheme(cyber ? .dark : .light)
    }
}

enum Route: Hashable {
    case receipt(String), stats(Date), settings(Int), duplicates, help, about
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
    @State private var drawer = false
    @State private var intro = false
    @AppStorage("introSeen") private var introSeen = false

    /// 桌面图标跟着界面风格走：赛博用赛博猫，普通用原来的图标。系统会弹一个「已更改图标」的提示，这个关不掉。
    private func syncIcon() {
        let name: String? = store.cyber ? "AppIconCyber" : nil
        guard UIApplication.shared.supportsAlternateIcons, UIApplication.shared.alternateIconName != name else { return }
        UIApplication.shared.setAlternateIconName(name)
    }

    @State private var dragX: CGFloat = 0
    private let drawerWidth: CGFloat = 290

    /// 「版本 1.0（12）」
    private static var version: String {
        let info = Bundle.main.infoDictionary
        let v = info?["CFBundleShortVersionString"] as? String ?? "?"
        let b = info?["CFBundleVersion"] as? String ?? "?"
        return T("版本 \(v)（\(b)）")
    }

    /// 主页现在向右推了多少（0 = 关着，drawerWidth = 全开），手指拖动时跟着走。
    private var shift: CGFloat { min(drawerWidth, max(0, (drawer ? drawerWidth : 0) + dragX)) }

    private func setDrawer(_ on: Bool) {
        withAnimation(.easeOut(duration: 0.22)) { drawer = on; dragX = 0 }
    }

    /// 横着拖：关着时从主页往右拉开，开着时往左推回去。
    /// 开始拖之后，下面的滚动和按钮点击都会被取消，所以不会抖，也不会顺手点到按钮。
    private var drawerPan: some View {
        DrawerPan(
            canBegin: { vx in
                drawer ? vx < 0 : (vx > 0 && tab == 0 && path.isEmpty && flow == nil && !chatting)
            },
            changed: { dragX = $0 },
            ended: { t, v in
                let end = (drawer ? drawerWidth : 0) + t + v * 0.2
                setDrawer(end > drawerWidth / 2)
            })
    }

    /// 像 X 那样：设置菜单在主页后面，主页被推到右边，点哪一类就进哪一类设置。
    private var drawerPanel: some View {
        let theme = store.theme
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                CatAvatar(size: 44)
                Text("大饼记账").font(store.cyber ? Theme.pixel(22) : .title3.weight(.black))
            }
            .padding(.bottom, 18)
            Text("设置").font(.caption).foregroundStyle(theme.secondary).padding(.bottom, 4)
            ForEach(SettingsView.tabs.indices, id: \.self) { i in
                Button {
                    // 主页直接回到原位不要滑动，免得和设置页一起从右往左走。
                    var instant = Transaction()
                    instant.disablesAnimations = true
                    withTransaction(instant) { drawer = false; dragX = 0 }
                    path = [.settings(i)]
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: SettingsView.tabs[i].icon).font(.system(size: 20)).frame(width: 28)
                        Text(LocalizedStringKey(SettingsView.tabs[i].name)).font(.system(size: 17, weight: .semibold))
                        Spacer()
                    }
                    .frame(height: 50)
                    .contentShape(Rectangle())
                }
            }
            Spacer()
            // 横线下面是应用本身的信息，和上面的设置分开。
            Rectangle().fill(theme.divider).frame(height: 1).padding(.vertical, 8)
            ForEach([("帮助", "questionmark.circle", Route.help), ("大饼是谁", "pawprint", Route.about)], id: \.0) { title, icon, route in
                Button {
                    var instant = Transaction()
                    instant.disablesAnimations = true
                    withTransaction(instant) { drawer = false; dragX = 0 }
                    path = [route]
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: icon).font(.system(size: 18)).frame(width: 28)
                        Text(LocalizedStringKey(title)).font(.system(size: 15, weight: .semibold))
                        Spacer()
                    }
                    .frame(height: 44)
                    .contentShape(Rectangle())
                }
            }
            Text("大饼记账 \(Self.version)")
                .font(.caption).foregroundStyle(theme.secondary)
                .padding(.bottom, 24)
        }
        .foregroundStyle(theme.text)
        .padding(.horizontal, 22).padding(.top, 60)
        .frame(width: drawerWidth)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(theme.background.ignoresSafeArea())
        .accessibilityHidden(!drawer)
    }
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack(alignment: .leading) {
        drawerPanel
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                Group {
                    switch tab {
                    case 0: HomeView(path: $path, showAll: { tab = 2 }, openMenu: { setDrawer(true) })
                    case 1: PricesView()
                    case 3: StatsView(month: Date().startOfMonth, path: $path, isTab: true)
                    default: DetailsView(path: $path)
                    }
                }
                .frame(maxHeight: .infinity)
                bottomBar
            }
            // 抽屉开着时，主页只当一块盖子：点一下收回去，不触发下面的按钮。
            .overlay {
                if shift > 0 { Color.clear.contentShape(Rectangle()).onTapGesture { setDrawer(false) } }
            }
            .background(store.theme.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .receipt(let id): ReceiptDetailView(id: id) { flow = .confirm($0) }
                case .stats(let month): StatsView(month: month, path: $path)
                case .settings(let tab): SettingsView(path: $path, tab: tab)
                case .duplicates: DuplicatesView(path: $path)
                case .help: HelpView { intro = true }
                case .about: AboutView()
                }
            }
        }
        // 用 mask 而不是 clipShape：连状态栏和底部横条那两块一起跟着页面滑走。
        .mask { RoundedRectangle(cornerRadius: shift > 0 ? 44 : 0).ignoresSafeArea() }
        .shadow(color: .black.opacity(shift > 0 ? 0.22 : 0), radius: 14)
        .offset(x: shift)
        }
        .background { drawerPan.frame(width: 0, height: 0) }
        .foregroundStyle(store.theme.text)
        .neonGrid()
        .fullScreenCover(item: $flow) { current in
            NavigationStack {
                switch current {
                case .scan: ScanView(flow: $flow) { flow = nil; path = [.settings(3)] }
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
        .fullScreenCover(isPresented: $intro) {
            IntroView(close: { intro = false }) {
                intro = false
                path = [.settings(3)]
            }
            .foregroundStyle(store.theme.text)
            .neonGrid()
        }
        .onAppear {
            // 只给新安装的人看：已经记过账的老用户升级后不弹。
            if !introSeen && store.receipts.isEmpty && store.incomes.isEmpty { intro = true }
            introSeen = true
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
        .onChange(of: store.cyber, initial: true) { syncIcon() }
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
                item("首页", tab == 0) { tab = 0 }
                item("统计", tab == 3) { tab = 3 }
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
                item("价格", tab == 1) { tab = 1 }
                item("明细", tab == 2) { tab = 2 }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.top, 6)
        // 分隔线放在背景层，不能压在扫小票按钮上。
        .background(alignment: .top) { Rectangle().fill(store.theme.divider).frame(height: 1) }
        .background(store.theme.background.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .topLeading) { PeekCat { chatting = true }.offset(x: 18, y: -45) }
        .zIndex(1)
    }

    private func item(_ title: String, _ selected: Bool,_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                if store.cyber {
                    PixelShape(rows: title == "首页" ? Pixel.catFace : title == "统计" ? Pixel.yarn : title == "价格" ? Pixel.fish : Pixel.pawBook)
                        .frame(width: 24, height: 24)
                } else {
                    CatTabIcon(title: title, selected: selected)
                }
                Text(LocalizedStringKey(title)).font(store.cyber ? Theme.pixel(12) : .system(size: 11, weight: selected ? .bold : .regular))
            }
            .foregroundStyle(selected ? store.theme.accent : store.theme.secondary)
            .frame(maxWidth: .infinity, minHeight: 44)
        }
    }
}
