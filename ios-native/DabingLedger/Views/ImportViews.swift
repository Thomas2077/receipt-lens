import PhotosUI
import SwiftUI

/// 拍小票 / 相册 / 手动录入。
struct ScanView: View {
    @Environment(Store.self) private var store
    @Binding var flow: Flow?
    @State private var picked: PhotosPickerItem?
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
                if !Claude.configured {
                    Text("还没配置 Claude API Key（设置里填写），拍照后需要手动录入商品").font(.caption).foregroundStyle(store.theme.warning)
                }
                if let error {
                    Text(error).font(.caption).foregroundStyle(store.theme.warning)
                    if let failed { Button("改为手动录入") { manual(failed) } }
                }
            }
            Spacer()
            if !busy {
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button("拍照", systemImage: "camera") { camera = true }
                        .buttonStyle(BigButtonStyle(theme: store.theme, filled: true))
                }
                PhotosPicker(selection: $picked, matching: .images) {
                    Label("从相册选择", systemImage: "photo")
                }
                .buttonStyle(BigButtonStyle(theme: store.theme))
                Button("上传截图", systemImage: "square.and.arrow.up") { flow = .screenshots(nil) }
                    .buttonStyle(BigButtonStyle(theme: store.theme))
                Button("不拍照，手动记一笔") { manual(nil) }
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
        .onChange(of: picked) {
            guard let item = picked else { return }
            picked = nil
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    recognize(image)
                } else {
                    error = "图片读取失败"
                }
            }
        }
        .onDisappear { task?.cancel() }
    }

    private func manual(_ image: UIImage?) {
        let jpeg = image.flatMap { Images.jpeg($0) }
        flow = .confirm(Draft(receipt: ReceiptData(), photos: image.map { [$0] } ?? [], newImage: jpeg))
    }

    private func recognize(_ image: UIImage) {
        guard Claude.configured else { return manual(image) }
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

/// 上传截图：本机识别文字，只把文字发给模型。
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
                    Text("订单、支付账单、小票截图都可以，最多 \(Self.maxShots) 张，按从上到下的顺序选。重叠的商品会标出来让你删。")
                    Text("文字在手机上识别，只把文字发给模型。")
                    Text("背面双击记账：在「快捷指令」里新建「截屏」+「识别截图记账」，再到 设置 → 辅助功能 → 触控 → 轻点背面 → 轻点两下 里选它。")
                    if !Claude.configured { Text("还没配置 Claude API Key，请到设置里填写").foregroundStyle(store.theme.warning) }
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
                PhotosPicker(selection: $picked, maxSelectionCount: Self.maxShots, selectionBehavior: .ordered, matching: .images) {
                    Label("上传截图", systemImage: "photo").frame(maxWidth: .infinity).foregroundStyle(store.theme.background)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!Claude.configured)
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
                if images.count == items.count { recognize(images) } else { error = "有图片读取失败" }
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
                var texts: [String] = []
                // OCR 用原图。
                for image in images { texts.append(try await OCR.read(image, languages: OCR.languages(for: store.currency))) }
                guard !texts.joined().trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw AppError("截图里没识别到文字") }
                let receipt = try await Recognition.screenshots(texts, cnyRate: manual)
                try Task.checkCancellation()
                flow = .confirm(Draft(receipt: receipt, photos: images, newImage: Images.jpeg(images[0])))
            } catch {
                self.error = error.localizedDescription
                busy = false
            }
        }
    }
}
