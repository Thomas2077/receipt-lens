import PhotosUI
import SwiftUI

/// 拍小票 / 相册导入 / 手动录入。
struct ScanView: View {
    @Environment(Store.self) private var store
    @Binding var flow: Flow?
    var openSettings: () -> Void
    @State private var picked: [PhotosPickerItem] = []
    @State private var needsKey = false
    @State private var camera = false
    @State private var busy = false
    @State private var success = false
    @State private var error: String?
    @State private var failed: UIImage?
    @State private var task: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            if busy {
                LoadingCat(done: success)
            } else {
                Image(systemName: "doc.text").font(.system(size: 56)).foregroundStyle(store.theme.accent)
                    .frame(width: 180, height: 240)
                    .background(store.theme.card, in: .rect(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(store.theme.accent, style: StrokeStyle(lineWidth: 2, dash: [8, 6])))
                Text("把整张小票放进画面，光线充足效果更好").font(.subheadline).foregroundStyle(store.theme.secondary)
                Text("支持小票照片，PayPay、支付宝、微信账单截图").font(.caption).foregroundStyle(store.theme.secondary)
                if let error {
                    Text(error).font(.caption).foregroundStyle(store.theme.warning)
                    if let failed { Button("改为手动录入") { manual(failed) } }
                }
            }
            Spacer()
            if !busy {
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button {
                        if LLM.configured { camera = true } else { needsKey = true }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "camera")
                            Text("拍照")
                            if !LLM.configured {
                                Text("（需要 API Key）").font(.footnote).foregroundStyle(store.theme.accent)
                            }
                        }
                    }
                    .buttonStyle(BigButtonStyle(theme: store.theme, filled: LLM.configured))
                }
                PhotosPicker(selection: $picked, maxSelectionCount: ScreenshotsView.maxShots, selectionBehavior: .ordered, matching: .images) {
                    Label("从相册导入", systemImage: "photo")
                }
                .buttonStyle(BigButtonStyle(theme: store.theme, filled: !LLM.configured))
                Button { manual(nil) } label: {
                    Label("手动记一笔", systemImage: "pencil")
                }
                .buttonStyle(BigButtonStyle(theme: store.theme))
                Divider().overlay(store.theme.divider).padding(.vertical, 4)
                Button("背面双击记账怎么设置") { flow = .screenshots(nil) }.font(.footnote)
            }
        }
        .controlSize(.large)
        .multilineTextAlignment(.center)
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(store.theme.background.ignoresSafeArea())
        .navigationTitle("拍小票")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("关闭", systemImage: "xmark") { flow = nil } } }
        .fullScreenCover(isPresented: $camera) { CameraPicker { recognize($0) }.ignoresSafeArea() }
        .alert("拍照需要 API Key", isPresented: $needsKey) {
            Button("去设置", action: openSettings)
            Button("取消", role: .cancel) {}
        } message: {
            Text("在设置里填写后才能识别拍下的小票。支付账单截图不用 Key，可以从相册导入。")
        }
        .onChange(of: picked) {
            guard !picked.isEmpty else { return }
            let items = picked
            picked = []
            // 苹果的截屏是 PNG，相机照片是 HEIC / JPEG。
            let screenshot = items.count > 1 || items[0].supportedContentTypes.contains(.png)
            Task {
                var images: [UIImage] = []
                for item in items {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) { images.append(image) }
                }
                if images.count == items.count { importImages(images, screenshot: screenshot) } else { error = T("有图片读取失败") }
            }
        }
        .onDisappear { task?.cancel() }
    }

    /// 相册里选的图：先在本机认支付账单，认不出再交给模型。
    private func importImages(_ images: [UIImage], screenshot: Bool) {
        busy = true
        error = nil
        failed = nil
        task = Task {
            do {
                if let entries = try await Importer.bill(images) {
                    flow = .batch(entries, rates: [:])
                    return
                }
                guard LLM.configured else {
                    failed = images[0]
                    throw AppError("没认出账单。识别小票需要 API Key，也可以手动记一笔。")
                }
                if !screenshot {
                    // 不是小票（比如转存成 JPEG 的订单截图）就按截图再认一次。
                    if let jpeg = Images.jpeg(images[0]), let receipt = try? await Recognition.receipt(jpeg) {
                        try Task.checkCancellation()
                        flow = .confirm(Draft(receipt: receipt, photos: images, newImage: jpeg))
                        return
                    }
                    try Task.checkCancellation()
                }
                let receipt = try await Importer.screenshots(images, currency: store.currency, cnyRate: 0)
                try Task.checkCancellation()
                flow = .confirm(Draft(receipt: receipt, photos: images, newImage: Images.jpeg(images[0])))
            } catch {
                self.error = error.localizedDescription
                if failed == nil { failed = images[0] }
                busy = false
            }
        }
    }

    private func manual(_ image: UIImage?) {
        let jpeg = image.flatMap { Images.jpeg($0) }
        flow = .confirm(Draft(receipt: ReceiptData(), photos: image.map { [$0] } ?? [], newImage: jpeg))
    }

    private func recognize(_ image: UIImage) {
        guard let jpeg = Images.jpeg(image) else { return }
        busy = true
        error = nil
        task = Task {
            do {
                let receipt = try await Recognition.receipt(jpeg)
                try Task.checkCancellation()
                // 先让大饼抓住逗猫棒庆祝一下，再进确认页。
                success = true
                try await Task.sleep(for: .seconds(1.8))
                flow = .confirm(Draft(receipt: receipt, photos: [image], newImage: jpeg))
            } catch {
                self.error = error.localizedDescription
                failed = image
                busy = false
            }
        }
    }
}

private enum Importer {
    /// 支付账单在本机解析（有 Key 时再让模型分类）；不是账单返回 nil。日语优先时三种账单认得最准。
    static func bill(_ images: [UIImage]) async throws -> [BillParser.Entry]? {
        var shots: [[String]] = []
        for image in images {
            shots.append(try await OCR.read(image, languages: OCR.languages(for: "JPY")).components(separatedBy: "\n"))
        }
        try Task.checkCancellation()
        guard let entries = BillParser.parse(shots) else { return nil }
        guard !entries.isEmpty else { throw AppError("没认到完整的交易记录。截图里要能看到金额和时间。") }
        guard LLM.configured else { return entries }
        let sorted = await Recognition.categorize(entries)
        try Task.checkCancellation()
        return sorted
    }

    /// 本机识别文字，只把文字发给模型。
    static func screenshots(_ images: [UIImage], currency: String, cnyRate: Double) async throws -> ReceiptData {
        var texts: [String] = []
        // OCR 用原图。
        for image in images { texts.append(try await OCR.read(image, languages: OCR.languages(for: currency))) }
        guard !texts.joined().trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw AppError("截图里没识别到文字") }
        return try await Recognition.screenshots(texts, cnyRate: cnyRate)
    }
}

/// 上传截图（快捷指令和背面双击进来的页面）。
struct ScreenshotsView: View {
    static let maxShots = 8
    @Environment(Store.self) private var store
    @Binding var flow: Flow?
    /// 快捷指令传进来的截图
    var shot: Data?
    @State private var picked: [PhotosPickerItem] = []
    @State private var rate = ""
    @State private var edited = false
    @State private var busy = false
    @State private var error: String?
    @State private var handled = false
    @State private var task: Task<Void, Never>?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if busy {
                    LoadingCat().padding(.top, 20)
                } else {
                    if store.currency != "CNY" {
                        HStack {
                            Text("1 元人民币 =")
                            TextField("汇率", text: Binding(get: { rate }, set: { rate = $0; edited = true }))
                                .keyboardType(.decimalPad)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 110)
                            Text(Money.name(store.currency))
                        }
                        if !edited && !rate.isEmpty { Text("这是最新汇率。不改的话按下单当天的汇率换算") }
                    }
                    Text(LLM.configured
                         ? "PayPay、支付宝、微信支付的账单列表：手机上识别，一次记多笔；只把商家名发给模型分类。"
                         : "PayPay、支付宝、微信支付的账单列表：全部在手机上识别，一次记多笔。")
                    if LLM.configured {
                        Text("订单、小票等其他截图：手机识别文字后，只把文字发给模型。")
                    } else {
                        Text("订单、小票等其他截图需要在设置里填模型 API Key。")
                    }
                    Text("最多 \(Self.maxShots) 张，按从上到下的顺序选。")
                    Text("背面双击记账：在「快捷指令」里新建「截屏」+「识别截图记账」，再到 设置 → 辅助功能 → 触控 → 轻点背面 → 轻点两下 里选它。")
                    if let error { Text(error).foregroundStyle(store.theme.warning) }
                }
            }
            .font(.subheadline)
            .multilineTextAlignment(.center)
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .keyboardDone()
        .safeAreaInset(edge: .bottom) {
            if !busy {
                let bg = store.theme.background
                PhotosPicker(selection: $picked, maxSelectionCount: Self.maxShots, selectionBehavior: .ordered, matching: .images) {
                    Label("上传截图", systemImage: "photo").frame(maxWidth: .infinity).foregroundStyle(bg)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(20)
            }
        }
        .background(store.theme.background.ignoresSafeArea())
        .navigationTitle("上传截图")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("关闭", systemImage: "xmark") { flow = nil } } }
        .task {
            if let shot, !handled {
                handled = true
                if let image = UIImage(data: shot) { recognize([image]) }
            }
            if store.currency != "CNY", let latest = await Rates.fetch(from: "CNY", to: store.currency), !edited {
                rate = String(latest)
            }
        }
        .onChange(of: picked) {
            guard !picked.isEmpty else { return }
            let items = picked
            picked = []
            Task {
                var images: [UIImage] = []
                for item in items {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) { images.append(image) }
                }
                if images.count == items.count { recognize(images) } else { error = T("有图片读取失败") }
            }
        }
        .onDisappear { task?.cancel() }
    }

    private func recognize(_ images: [UIImage]) {
        busy = true
        error = nil
        let manual = edited ? Double(rate.replacingOccurrences(of: ",", with: ".")) ?? 0 : 0
        task = Task {
            do {
                if let entries = try await Importer.bill(images) {
                    flow = .batch(entries, rates: manual > 0 && store.currency != "CNY" ? ["CNY": manual] : [:])
                    return
                }
                guard LLM.configured else {
                    throw AppError("认不出这张截图。没有 API Key 时只支持 PayPay、支付宝、微信支付的账单列表截图；淘宝订单请改传支付宝或微信账单。")
                }
                let receipt = try await Importer.screenshots(images, currency: store.currency, cnyRate: manual)
                try Task.checkCancellation()
                flow = .confirm(Draft(receipt: receipt, photos: images, newImage: Images.jpeg(images[0])))
            } catch {
                self.error = error.localizedDescription
                busy = false
            }
        }
    }
}
