import SwiftUI

/// 第一次打开时的 4 页引导；帮助页里可以再看一遍。
struct IntroView: View {
    @Environment(Store.self) private var store
    var close: () -> Void
    var openSettings: () -> Void
    @State private var page = 0
    private let last = 3

    var body: some View {
        let theme = store.theme
        VStack(spacing: 16) {
            HStack {
                Spacer()
                Button("跳过", action: close)
                    .foregroundStyle(theme.secondary)
                    .opacity(page < last ? 1 : 0)
                    .disabled(page == last)
            }
            .padding(.horizontal, 24)
            TabView(selection: $page) {
                slide(0, "欢迎用大饼记账", "拍一张小票，大饼帮你记好每一件商品。账本只存在这台手机上。") {}
                slide(1, "记账和看账", "怎么顺手怎么记。") {
                    row("camera", "扫小票", "底部中间的按钮：拍照、选截图，或手动记一笔。")
                    row("bubble.left", "跟大饼说", "点左下角的猫头，说一句「午饭花了 800」。")
                    row("chart.pie", "看账", "底栏里有统计、价格和明细。")
                }
                slide(2, "请大饼上岗", "扫小票和聊天要用大模型，需要填你自己的 API Key。Key 只保存在这台手机的钥匙串里。不填也能手动记账。") {
                    Button("去设置", action: openSettings)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(theme.accent)
                }
                slide(3, "还可以这样用", "详细步骤在左侧菜单的「帮助」里。") {
                    row("hand.tap", "轻点背面", "在账单页面敲两下手机背面，截屏记账。")
                    row("mic", "Siri", "对 Siri 说「跟大饼记账说」。")
                    row("square.grid.2x2", "小组件", "在桌面和锁屏上直接开始记账。")
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            HStack(spacing: 8) {
                ForEach(0...last, id: \.self) { i in
                    Circle().fill(i == page ? theme.accent : theme.divider).frame(width: 8, height: 8)
                }
            }
            .accessibilityHidden(true)
            Button {
                if page < last { withAnimation { page += 1 } } else { close() }
            } label: {
                Text(page < last ? "下一步" : "开始记账")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(theme.background)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(theme.accent, in: .capsule)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 24)
        }
        .padding(.vertical, 16)
        .background(theme.background.ignoresSafeArea())
    }

    private func slide(_ index: Int, _ title: LocalizedStringKey, _ text: LocalizedStringKey,
                       @ViewBuilder extra: () -> some View) -> some View {
        ScrollView {
            VStack(spacing: 18) {
                CatAvatar(size: 120).padding(.top, 40)
                Text(title).font(.title.bold()).multilineTextAlignment(.center)
                Text(text).foregroundStyle(store.theme.secondary).multilineTextAlignment(.center)
                extra()
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 28)
        }
        .tag(index)
    }

    private func row(_ icon: String, _ title: LocalizedStringKey, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon).font(.system(size: 20)).foregroundStyle(store.theme.accent).frame(width: 28)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 15, weight: .semibold))
                Text(text).font(.system(size: 14)).foregroundStyle(store.theme.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(store.theme.card, in: .rect(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(store.theme.divider))
    }
}
