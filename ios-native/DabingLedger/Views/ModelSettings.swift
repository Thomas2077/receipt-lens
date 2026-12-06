import SwiftUI

/// 设置页里的「识别和聊天用的模型」：服务商、Key、模型。
struct ModelSettings: View {
    @Environment(Store.self) private var store
    @State private var provider = Provider.current

    var body: some View {
        Labeled("模型服务商（识别和聊天都用它）") {
            Chips(options: Provider.allCases.map(\.name), selected: { $0 == provider.name }) { name in
                guard let next = Provider.allCases.first(where: { $0.name == name }) else { return }
                provider = next
                Provider.current = next
            }
        }
        // 换服务商时重建，输入框不串。
        ProviderForm(provider: provider).id(provider)
    }
}

private struct ProviderForm: View {
    @Environment(Store.self) private var store
    let provider: Provider
    @State private var base = ""
    @State private var key = ""
    @State private var hasKey = false
    @State private var model = ""
    @State private var models: [String] = []
    @State private var loading = false
    @State private var error: String?
    @State private var poweringUp = false

    /// 列表太长时，按输入框里的字筛选。
    private var shown: [String] {
        let matches = models.filter { model.isEmpty || $0.localizedCaseInsensitiveContains(model) }
        return Array((matches.isEmpty || models.contains(model) ? models : matches).prefix(40))
    }

    var body: some View {
        let theme = store.theme
        VStack(alignment: .leading, spacing: 20) {
            if provider == .custom {
                Labeled("接口地址（OpenAI 兼容，https 开头，一般以 /v1 结尾）") {
                    TextField("https://…/v1", text: $base)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .fieldBox(theme)
                        .onChange(of: base) {
                            UserDefaults.standard.set(base, forKey: "llmBaseURL")
                            models = []
                        }
                }
            }
            Labeled("\(provider.name) API Key（只保存在这台手机的钥匙串里）") {
                SecureField(hasKey ? "已保存（输入新的可替换）" : "粘贴 API Key", text: $key)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .fieldBox(theme)
                Button("保存 Key") {
                    provider.saveKey(key)
                    key = ""
                    hasKey = provider.apiKey != nil
                    if hasKey {
                        // 盖上来的动画自己做，系统的上滑动画关掉。
                        var instant = Transaction()
                        instant.disablesAnimations = true
                        withTransaction(instant) { poweringUp = true }
                    }
                }
                .buttonStyle(BigButtonStyle(theme: theme))
                .disabled(key.isEmpty)
                if hasKey {
                    Button("删除 Key", role: .destructive) {
                        provider.saveKey("")
                        hasKey = false
                        models = []
                    }
                }
            }
            Labeled("模型") {
                TextField("填模型名，或从下面获取列表", text: $model)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .fieldBox(theme)
                    .onChange(of: model) { provider.setModel(model) }
                Button(loading ? "正在获取…" : "获取可用模型") { load() }
                    .buttonStyle(BigButtonStyle(theme: theme))
                    .disabled(!hasKey || loading || provider.baseURL == nil)
                if let error { Text(error).font(.caption).foregroundStyle(theme.warning) }
                Chips(options: shown, selected: { $0 == model }) { model = $0 }
                Text("账单内容会发给你选的服务商。拍小票需要能看图片的模型。")
                    .font(.caption).foregroundStyle(theme.secondary)
            }
        }
        .fullScreenCover(isPresented: $poweringUp) {
            PowerUpView { poweringUp = false }
                .presentationBackground(.clear)
        }
        .onAppear {
            base = provider.customBase
            model = provider.model
            hasKey = provider.apiKey != nil
        }
    }

    private func load() {
        loading = true
        error = nil
        Task {
            do { models = try await LLM.models(provider) }
            catch { self.error = error.localizedDescription }
            loading = false
        }
    }
}
