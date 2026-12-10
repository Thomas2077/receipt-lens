import SwiftUI

/// 抽屉里的「帮助」：几条常用操作的说明。
struct HelpView: View {
    @Environment(Store.self) private var store
    var showIntro: () -> Void

    private let items: [(LocalizedStringKey, LocalizedStringKey)] = [
        ("怎么记一笔？", "点底部中间的「扫小票」拍照、选截图，或者选手动记一笔；也可以点猫头说一句话，让大饼帮你记。"),
        ("扫小票需要什么？", "要在设置的「大饼」里填模型的 API Key。Key 只保存在这台手机的钥匙串里。"),
        ("怎么设置「轻点背面」截屏记账？", """
        设置一次后，在账单或订单页面敲两下手机背面就能记账。
        1. 打开 iPhone 的「快捷指令」App，点右上角「+」。
        2. 添加操作，搜「截屏」，选它。
        3. 再添加操作，搜「识别截图记账」（大饼记账的操作），放在「截屏」下面。它的图片应显示为「截屏」。
        4. 把这个快捷指令起名为「识别截图记账」。
        5. 打开 iPhone 的「设置」→「辅助功能」→「触控」→「轻点背面」→「轻点两下」，在列表下方选「识别截图记账」。
        """),
        ("敲背面没反应？", "先在「快捷指令」里直接点「识别截图记账」试一次，有权限提示就点允许。能运行但敲击没反应时，检查「轻点两下」选的是不是它；手机壳太厚可以摘掉再试。"),
        ("怎么用 Siri 记账？", "对 Siri 说「跟大饼记账说」，它问你要说什么时，说「午饭花了 800」这样的一句话。需要先在设置的「大饼」里配置好模型。"),
        ("怎么开旅行账本？","首页卡片右上角点「个人账本」，选「新建账本」。在哪个账本里记，就记进哪个账本。"),
        ("账户余额怎么看？", "首页卡片里的「余额」，默认隐藏金额，点眼睛并通过 Face ID 才会显示。"),
        ("数据会丢吗？", "数据只在这台手机上。每天第一次打开会自动备份到「文件」App，也可以在设置的「数据」里手动导出。"),
    ]

    @ViewBuilder private func shot(_ caption: LocalizedStringKey, _ name: String) -> some View {
        Text(caption).font(.caption).padding(.top, 6)
        Image(name).resizable().scaledToFit()
            .clipShape(.rect(cornerRadius: 10))
            .accessibilityLabel(caption)
    }

    var body: some View {
        let theme = store.theme
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Button("重新看引导", systemImage: "sparkles", action: showIntro)
                    .font(.system(size: 15, weight: .semibold))
                ForEach(items.indices, id: \.self) { i in
                    let (q, a) = items[i]
                    VStack(alignment: .leading, spacing: 6) {
                        Text(q).font(.system(size: 15, weight: .semibold))
                        Text(a).font(.system(size: 14)).foregroundStyle(theme.secondary)
                        if i == 2 {
                            shot("第 1–4 步做好后是这样：", "HelpShortcut")
                            shot("第 5 步选中它：", "HelpBackTap")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(theme.card, in: .rect(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.divider))
                }
            }
            .padding(20)
        }
        .themed(theme)
        .navigationTitle("帮助")
    }
}
