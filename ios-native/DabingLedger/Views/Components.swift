import SwiftUI

struct Card<Content: View>: View {
    @Environment(Store.self) private var store
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(store.theme.card, in: .rect(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(store.theme.divider))
            .background {
                // 阴影单独画在底下，避免文字也带阴影。
                RoundedRectangle(cornerRadius: 20).fill(store.theme.card)
                    .shadow(color: store.cyber ? .clear : Color(hex: 0x785A32).opacity(0.1), radius: 10, y: 6)
            }
    }
}

struct Amount: View {
    @Environment(Store.self) private var store
    var value: Int
    var size: CGFloat = 15
    var color: Color?
    /// 不填就是记账货币。
    var code: String?
    var body: some View {
        let text = Money.format(value, code: code ?? Money.home)
        Group {
            if store.cyber, let rows = Pixel.text(text) {
                let height = size * 0.75
                let ratio = CGFloat(rows[0].count) / 7
                // 放不下时按比例缩小。
                PixelShape(rows: rows)
                    .aspectRatio(ratio, contentMode: .fit)
                    .frame(maxWidth: height * ratio, maxHeight: height)
                    .accessibilityLabel(text)
            } else {
                Text(text)
                    .font(store.theme.number(size))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .foregroundStyle(color ?? store.theme.text)
        .shadow(color: store.cyber && size >= 24 ? Color(hex: 0xFF3DA8) : .clear, radius: 8)
    }
}

struct Chips: View {
    @Environment(Store.self) private var store
    var options: [String]
    var selected: (String) -> Bool
    var tap: (String) -> Void
    /// 给每个选项前面配一个像素图标（分类选择用）。
    var icons: ((String) -> String?)?
    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(options, id: \.self) { option in
                Button { tap(option) } label: {
                    HStack(spacing: 6) {
                        if let name = icons?(option) { SpriteIcon(category: name, size: 20) }
                        Text(option)
                    }
                }
                    .font(.system(size: 14))
                    .padding(.horizontal, 12)
                    .frame(minHeight: 34)
                    .foregroundStyle(selected(option) ? store.theme.background : store.theme.text)
                    .background(selected(option) ? store.theme.accent : store.theme.card, in: .capsule)
                    .overlay(Capsule().stroke(store.theme.divider))
                    .buttonStyle(.plain)
            }
        }
    }
}

/// 分类选择，末尾的「＋」可以自己加一个。
struct CategoryChips: View {
    var selected: String
    var pick: (String) -> Void
    @State private var adding = false
    @State private var name = ""
    private static let plus = "＋ 添加"

    var body: some View {
        Chips(options: allCategories + [Self.plus], selected: { $0 == selected }, tap: { option in
            if option == Self.plus {
                name = ""
                adding = true
            } else {
                pick(option)
            }
        }, icons: { $0 == Self.plus ? nil : $0 })
        .alert("添加分类", isPresented: $adding) {
            TextField("例如 情绪进食", text: $name)
            Button("取消", role: .cancel) {}
            Button("添加") { if let added = CustomCategories.add(name) { pick(added) } }
        } message: {
            Text("最多 8 个字")
        }
    }
}

/// 自动换行排列。
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    private func arrange(_ width: CGFloat, _ subviews: Subviews) -> (points: [CGPoint], height: CGFloat) {
        var points: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width {
                x = 0
                y += line + spacing
                line = 0
            }
            points.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            line = max(line, size.height)
        }
        return (points, y + line)
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        return CGSize(width: width, height: arrange(width, subviews).height)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, p) in zip(subviews, arrange(bounds.width, subviews).points) {
            view.place(at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y), proposal: .unspecified)
        }
    }
}

struct ReceiptRow: View {
    @Environment(Store.self) private var store
    var receipt: ReceiptData
    var body: some View {
        HStack(spacing: 12) {
            Text(Fmt.monthDay(receipt.date))
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(store.theme.accent)
                .frame(width: 44, height: 44)
                .background(store.theme.accent.opacity(0.1), in: .rect(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(receipt.store).font(.system(size: 14, weight: .bold)).lineLimit(1)
                    if receipt.needsReview { Tag(text: "待确认") }
                    // 个人账本里混着旅行等账本的小票时，标出它属于哪本。
                    if store.currentLedger == nil, let name = store.ledgers.first(where: { $0.id == receipt.ledger })?.name {
                        Tag(text: name)
                    }
                }
                Text("\(receipt.items.first.map { "\($0.translatedName) 等 " } ?? "")\(receipt.count) 件")
                    .font(.caption)
                    .foregroundStyle(store.theme.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Amount(value: receipt.total)
        }
        .contentShape(.rect)
    }
}

struct ItemLine: View {
    @Environment(Store.self) private var store
    var item: ReceiptItem
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(item.originalName + (item.quantity > 1 ? " ×\(item.quantity)" : "")).lineLimit(1)
                Text("\(item.translatedName) · \(item.isUncertain ? "不确定，点击修改" : item.category)")
                    .font(.caption)
                    .foregroundStyle(item.isUncertain ? store.theme.warning : store.theme.secondary)
                    .lineLimit(1)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Amount(value: item.price)
                if item.maybeDuplicate == true {
                    Label("可能重复", systemImage: "square.on.square").font(.caption2).foregroundStyle(store.theme.warning)
                }
            }
        }
        .contentShape(.rect)
    }
}

/// 点开放大，可双指缩放、左右翻页。
struct PhotoViewer: View {
    @Environment(\.dismiss) private var dismiss
    var images: [UIImage]
    var body: some View {
        TabView {
            ForEach(images.indices, id: \.self) { ZoomableImage(image: images[$0]) }
        }
        .tabViewStyle(.page)
        .background(.black)
        .overlay(alignment: .topTrailing) {
            Button("关闭", systemImage: "xmark.circle.fill") { dismiss() }
                .labelStyle(.iconOnly).font(.largeTitle).foregroundStyle(.white).padding()
        }
    }
}

private struct ZoomableImage: UIViewRepresentable {
    var image: UIImage
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> UIScrollView {
        let scroll = UIScrollView()
        scroll.maximumZoomScale = 5
        scroll.delegate = context.coordinator
        let view = context.coordinator.view
        view.image = image
        view.contentMode = .scaleAspectFit
        view.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            view.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            view.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            view.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
            view.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor),
        ])
        return scroll
    }
    func updateUIView(_ uiView: UIScrollView, context: Context) {}
    final class Coordinator: NSObject, UIScrollViewDelegate {
        let view = UIImageView()
        func viewForZooming(in scrollView: UIScrollView) -> UIView? { view }
    }
}

struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onImage(image) }
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}

/// 系统的键盘工具栏在弹出面板里经常不显示，这里自己在键盘上方放「完成」。
private struct KeyboardDone: ViewModifier {
    @State private var shown = false
    func body(content: Content) -> some View {
        content
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if shown {
                    HStack {
                        Spacer()
                        Button("完成") {
                            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                        }
                        .bold()
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                    }
                    .background(.bar)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in shown = true }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in shown = false }
    }
}

extension View {
    /// 数字键盘上面的「完成」。
    func keyboardDone() -> some View { modifier(KeyboardDone()) }

    func themed(_ theme: Theme) -> some View {
        scrollContentBackground(.hidden).background(theme.background.ignoresSafeArea())
    }
}
