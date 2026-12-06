import SwiftUI

/// 抽屉里的「帮助」：几条常用操作的说明。
struct HelpView: View {
    @Environment(Store.self) private var store

    private let items: [(String, String)] = [
        ("怎么记一笔？", "点底部中间的「扫小票」拍照、选截图，或者选手动记一笔；也可以点猫头说一句话，让大饼帮你记。"),
        ("扫小票需要什么？", "要在设置的「大饼」里填模型的 API Key。Key 只保存在这台手机的钥匙串里。"),
        ("怎么开旅行账本？", "首页卡片右上角点「个人账本」，选「新建账本」。在哪个账本里记，就记进哪个账本。"),
        ("账户余额怎么看？", "首页卡片里的「账户」，默认隐藏金额，点眼睛并通过 Face ID 才会显示。"),
        ("数据会丢吗？", "数据只在这台手机上。每天第一次打开会自动备份到「文件」App，也可以在设置的「数据」里手动导出。"),
    ]

    var body: some View {
        let theme = store.theme
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(items, id: \.0) { q, a in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(q).font(.system(size: 15, weight: .semibold))
                        Text(a).font(.system(size: 14)).foregroundStyle(theme.secondary)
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
