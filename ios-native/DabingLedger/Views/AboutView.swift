import SwiftUI

/// 抽屉里的「大饼是谁」。照片之后再放，先用头像。
struct AboutView: View {
    @Environment(Store.self) private var store

    var body: some View {
        let theme = store.theme
        ScrollView {
            VStack(spacing: 16) {
                CatAvatar(size: 140)
                    .overlay(Circle().stroke(theme.divider, lineWidth: 2))
                Text("大饼").font(.system(size: 22, weight: .black))
                Text("大饼是我最喜欢的一只小猫。\n它是一只狸花猫，性格很外向。")
                    .font(.system(size: 15))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(theme.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(16)
                    .background(theme.card, in: .rect(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.divider))
            }
            .padding(20)
        }
        .themed(theme)
        .navigationTitle("大饼是谁")
    }
}
