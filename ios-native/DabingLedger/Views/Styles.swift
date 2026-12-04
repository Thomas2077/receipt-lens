import SwiftUI

/// 小节标题：前面有个猫爪。
struct SectionTitle: View {
    @Environment(Store.self) private var store
    var title: String
    init(_ title: String) { self.title = title }
    var body: some View {
        HStack(spacing: 6) {
            Paw(size: 18, color: store.theme.accent)
            Text(title).font(.system(size: 16, weight: .bold))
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
