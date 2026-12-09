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
    @State private var asking = false
    @State private var consented = false
    @State private var testing = false
    @State private var result: (ok: Bool, text: String)?

    private func save() {
        if !key.isEmpty {
            provider.saveKey(key)
            key = ""
            hasKey = provider.apiKey != nil
        }
        if hasKey { test() }
    }

    /// 马上发一个很小的请求，Key 或模型有问题当场就能看到。
    private func test() {
        testing = true
        result = nil
        Task {
            do {
                if provider.model.isEmpty {
                    // 还没选模型：先用模型列表验证 Key。
                    models = try await LLM.models(provider)
                    result = (true, T("Key 可以用。在下面选一个模型，再点“测试”。"))
                } else {
                    _ = try await LLM.send(["max_tokens": 256, "messages": [["role": "user", "content": "回复 OK"]]], timeout: 30)
                    result = (true, T("连接成功，\(provider.model) 可以用了。"))
                    // 盖上来的动画自己做，系统的上滑动画关掉。
                    var instant = Transaction()
                    instant.disablesAnimations = true
                    withTransaction(instant) { poweringUp = true }
                }
            } catch {
                result = (false, T("测试没通过：\(error.localizedDescription)"))
            }
            testing = false
        }
    }

    /// 去哪里申请 Key。
    private var keyPage: (url: String, note: String)? {
        switch provider {
        case .claude: ("https://platform.claude.com/settings/keys", T("需要先充值。"))
        case .openai: ("https://platform.openai.com/api-keys", T("需要先充值。"))
        case .gemini: ("https://aistudio.google.com/apikey", T("有免费额度，只想试试选它最省事。免费额度有次数限制，内容可能被 Google 用来改进产品。"))
        case .deepseek: ("https://platform.deepseek.com/api_keys", T("需要先充值。拍小票要能看图片的模型，先确认它有。"))
        case .custom: nil
        }
    }

    ///列表太长时，按输入框里的字筛选。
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
                            consented = LLM.consented(provider)
                        }
                }
            }
            if let keyPage, let url = URL(string: keyPage.url) {
                Labeled("怎么申请 Key") {
                    Text("1. 打开下面的网页并登录\n2. 新建一个 API Key，复制\n3. 回到这里粘贴并保存")
                        .font(.subheadline)
                    Link("去 \(provider.name) 申请 Key ↗", destination: url)
                        .font(.subheadline.bold())
                    Text("\(keyPage.note)\n费用由服务商收取，用便宜的模型，一张小票通常不到 1 日元；大模型会贵一些。")
                        .font(.caption).foregroundStyle(theme.secondary)
                }
            }
            Labeled("\(provider.name) API Key（只保存在这台手机的钥匙串里）") {
                SecureField(hasKey ? "已保存（输入新的可替换）" : "粘贴 API Key", text: $key)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .fieldBox(theme)
                Button("保存 Key") {
                    if consented { save() } else { asking = true }
                }
                .buttonStyle(BigButtonStyle(theme: theme))
                .disabled(key.isEmpty || provider.baseURL == nil)
                if hasKey && !consented {
                    Button("同意发送数据，开启 AI 功能") { asking = true }
                        .buttonStyle(BigButtonStyle(theme: theme))
                        .disabled(provider.baseURL == nil)
                }
                if hasKey && consented {
                    Button(testing ? "正在测试…" : "测试") { test() }
                        .buttonStyle(BigButtonStyle(theme: theme))
                        .disabled(testing || provider.baseURL == nil)
                }
                if let result {
                    Text(result.text).font(.caption).foregroundStyle(result.ok ? theme.income : theme.warning)
                }
                if hasKey {
                    Button("删除 Key", role: .destructive) {
                        provider.saveKey("")
                        result = nil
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
        .alert("数据会发给 \(provider.baseURL?.host() ?? provider.name)", isPresented: $asking) {
            Button("同意") {
                LLM.consent(provider)
                consented = true
                save()
            }
            Button("不同意", role: .cancel) {}
        } message: {
            Text("使用识别和聊天时，小票和截图图片、账单文字、你说的话转成的文字，以及回答问题需要的账目和余额，会发给这个第三方 AI 服务处理，按它的隐私政策保存和使用。不同意也可以手动记账。")
        }
        .onAppear {
            consented = LLM.consented(provider)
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
