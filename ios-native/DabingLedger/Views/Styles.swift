import SwiftUI

/// 赛博风格：整屏叠一层很淡的虚线横纹，上下游走、忽明忽暗，不挡点击。
private struct NeonGrid: ViewModifier {
    @Environment(Store.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content.overlay {
            if store.cyber {
                TimelineView(.animation(minimumInterval: 1 / 20, paused: reduceMotion)) { time in
                    let t = reduceMotion ? 0 : time.date.timeIntervalSinceReferenceDate
                    Canvas { context, size in
                        draw(context, size, t)
                    }
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
    }

    private func draw(_ context: GraphicsContext, _ size: CGSize, _ t: Double) {
        // 虚线横线整体上下游走，相邻两组错开明暗。
        let gap: CGFloat = 8
        let drift = CGFloat(sin(t * 0.9)) * 14
        for group in 0..<2 {
            var lines = Path()
            for y in stride(from: CGFloat(group) * gap - gap * 4, through: size.height + gap * 4, by: gap * 2) {
                lines.move(to: CGPoint(x: 0, y: y + drift))
                lines.addLine(to: CGPoint(x: size.width, y: y + drift))
            }
            let glow = 0.14 + 0.07 * sin(t * 3 + Double(group) * .pi)
            context.stroke(lines, with: .color(Color(hex: 0xA894FF).opacity(glow)),
                           style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
        }
    }
}

extension View {
    func neonGrid() -> some View { modifier(NeonGrid()) }
}

/// 小节标题：前面有个猫爪。
struct SectionTitle: View {
    @Environment(Store.self) private var store
    var title: String
    init(_ title: String) { self.title = title }
    var body: some View {
        HStack(spacing: 6) {
            if store.cyber {
                VStack(spacing: 3) {
                    ForEach(0..<3, id: \.self) { _ in Rectangle().frame(width: 18, height: 3) }
                }
                .foregroundStyle(Color(hex: 0xFF3DA8))
            } else {
                Paw(size: 18, color: store.theme.accent)
            }
            Text(title).font(.system(size: 16, weight: .bold))
                .foregroundStyle(store.cyber ? Color(hex: 0xFF3DA8) : store.theme.text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct Tag: View {
    @Environment(Store.self) private var store
    var text: String
    var good = false
    var body: some View {
        let color = good ? store.theme.income : store.theme.warning
        Text(text)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(color.opacity(0.13), in: .capsule)
    }
}

/// 底部弹出面板：标题、可滚动内容、底部两个大按钮。
struct EditorSheet<Content: View>: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var title: String
    var disabled = false
    /// 有值时左边按钮是「删除」，否则是「取消」。
    var delete: (() -> Void)?
    var confirm: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        let theme = store.theme
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(title).font(.system(size: 17, weight: .bold))
                content
                HStack(spacing: 12) {
                    Button(delete == nil ? "取消" : "删除") {
                        delete?()
                        dismiss()
                    }
                    .buttonStyle(BigButtonStyle(theme: theme))
                    Button("确定") {
                        confirm()
                        dismiss()
                    }
                    .buttonStyle(BigButtonStyle(theme: theme, filled: true))
                    .disabled(disabled)
                    .opacity(disabled ? 0.4 : 1)
                }
            }
            .padding(20)
        }
        .keyboardDone()
        .foregroundStyle(theme.text)
        .background(theme.background.ignoresSafeArea())
        .presentationDragIndicator(.visible)
    }
}

/// 上面小字标题，下面内容。
struct Labeled<Content: View>: View {
    @Environment(Store.self) private var store
    var label: String
    @ViewBuilder var content: Content
    init(_ label: String, @ViewBuilder content: () -> Content) {
        self.label = label
        self.content = content()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.system(size: 13)).foregroundStyle(store.theme.secondary)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension View {
    /// 带圆角描边的输入框。
    func fieldBox(_ theme: Theme) -> some View {
        font(.system(size: 15))
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(theme.card, in: .rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.divider))
    }
}

/// 向左一划删除一行（用在不是 List 的卡片里）。
struct SwipeToDelete<Content: View>: View {
    @Environment(Store.self) private var store
    var delete: () -> Void
    @ViewBuilder var content: Content
    @State private var offset: CGFloat = 0

    var body: some View {
        content
            .background(store.theme.card)
            .offset(x: offset)
            .background(alignment: .trailing) {
                if offset < 0 {
                    store.theme.warning.overlay(alignment: .trailing) {
                        Text("删除").bold().foregroundStyle(.white).padding(.trailing, 24)
                    }
                }
            }
            .clipped()
            .simultaneousGesture(
                DragGesture(minimumDistance: 20)
                    .onChanged { g in
                        // 只接管明显的向左横划，上下滚动照常。
                        if abs(g.translation.width) > abs(g.translation.height) * 1.5 { offset = min(0, g.translation.width) }
                    }
                    .onEnded { _ in
                        if offset < -96 { delete() }
                        withAnimation { offset = 0 }
                    }
            )
            .accessibilityAction(named: "删除", delete)
    }
}

/// 胶囊形分段选择。
struct PillPicker: View {
    @Environment(Store.self) private var store
    var options: [String]
    @Binding var selection: Int
    var body: some View {
        let theme = store.theme
        HStack(spacing: 0) {
            ForEach(options.indices, id: \.self) { i in
                Button { selection = i } label: {
                    Text(options[i])
                        .font(.system(size: 14, weight: selection == i ? .bold : .medium))
                        .foregroundStyle(selection == i ? (theme.dark ? theme.background : .white) : theme.secondary)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(selection == i ? theme.accent : .clear, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == i ? .isSelected : [])
            }
        }
        .padding(3)
        .background(theme.card, in: .capsule)
        .overlay(Capsule().stroke(theme.divider))
    }
}

struct SearchField: View {
    @Environment(Store.self) private var store
    var prompt: String
    @Binding var text: String
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(store.theme.secondary)
            TextField(prompt, text: $text).font(.system(size: 15)).submitLabel(.search)
            if !text.isEmpty {
                Button("清除", systemImage: "xmark.circle.fill") { text = "" }
                    .labelStyle(.iconOnly).foregroundStyle(store.theme.secondary).buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 46)
        .background(store.theme.card, in: .rect(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(store.theme.divider))
    }
}

/// 52 高的大按钮：filled 是主色实心，否则白底描边。
struct BigButtonStyle: ButtonStyle {
    var theme: Theme
    var filled = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: filled ? .bold : .semibold))
            .foregroundStyle(filled ? (theme.dark ? theme.background : .white) : theme.text)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(filled ? theme.accent : theme.card, in: .rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(filled ? .clear : theme.divider))
            .shadow(color: theme.dark && filled ? theme.accent.opacity(0.6) : .clear, radius: 10)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}
