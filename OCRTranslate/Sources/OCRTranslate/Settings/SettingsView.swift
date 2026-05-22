import SwiftUI

struct APIPreset {
    let name: String
    let baseURL: String
    let defaultModel: String

    static let all: [APIPreset] = [
        APIPreset(name: "DeepSeek",
                  baseURL: "https://api.deepseek.com/v1",
                  defaultModel: "deepseek-chat"),
        APIPreset(name: "OpenAI",
                  baseURL: "https://api.openai.com/v1",
                  defaultModel: "gpt-4o-mini"),
        APIPreset(name: "通义千问 DashScope (兼容模式)",
                  baseURL: "https://dashscope.aliyuncs.com/compatible-mode/v1",
                  defaultModel: "qwen-turbo"),
        APIPreset(name: "智谱 GLM",
                  baseURL: "https://open.bigmodel.cn/api/paas/v4",
                  defaultModel: "glm-4-flash"),
        APIPreset(name: "月之暗面 Kimi",
                  baseURL: "https://api.moonshot.cn/v1",
                  defaultModel: "moonshot-v1-8k"),
        APIPreset(name: "硅基流动 SiliconFlow",
                  baseURL: "https://api.siliconflow.cn/v1",
                  defaultModel: "Qwen/Qwen2.5-7B-Instruct"),
        APIPreset(name: "Ollama 本地",
                  baseURL: "http://localhost:11434/v1",
                  defaultModel: "qwen2.5:7b")
    ]
}

struct SettingsView: View {
    @ObservedObject private var settings = AppSettings.shared
    @State private var showAPIKey: Bool = false
    @State private var presetName: String = ""
    @State private var testState: TestState = .idle

    private enum TestState: Equatable {
        case idle
        case running
        case success(String)
        case failure(String)
    }

    var body: some View {
        TabView {
            hotkeyTab
                .tabItem { Label("快捷键", systemImage: "command") }
            apiTab
                .tabItem { Label("AI 模型", systemImage: "brain.head.profile") }
            ocrTab
                .tabItem { Label("OCR", systemImage: "text.viewfinder") }
            aboutTab
                .tabItem { Label("关于", systemImage: "info.circle") }
        }
        .frame(width: 620, height: 520)
    }

    // MARK: - 快捷键

    private var hotkeyTab: some View {
        Form {
            Section("全局快捷键") {
                HotkeyRecorderView(settings: settings)
                Text("应用在后台常驻时,按此快捷键会: ① 呼出系统选区截图 ② 自动 OCR ③ 自动翻译 ④ 弹出结果窗口。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section {
                Toggle("识别后自动翻译", isOn: $settings.autoTranslate)
            } footer: {
                Text("关闭后弹窗只显示 OCR 原文,不调用 AI。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("说明") {
                Label("默认快捷键为 ⌘1", systemImage: "1.circle")
                Label("若与其他软件冲突,可点「更改」重新录制", systemImage: "exclamationmark.triangle")
                Label("首次截图需在「系统设置 → 隐私 → 屏幕录制」中授权", systemImage: "lock.shield")
            }
        }
        .formStyle(.grouped)
        .padding(.top, 6)
    }

    // MARK: - API 配置

    private var apiTab: some View {
        Form {
            Section {
                Picker("快速填入", selection: $presetName) {
                    Text("— 选择服务商 —").tag("")
                    ForEach(APIPreset.all, id: \.name) { preset in
                        Text(preset.name).tag(preset.name)
                    }
                }
                .onChange(of: presetName) { _, newValue in
                    guard let p = APIPreset.all.first(where: { $0.name == newValue }) else { return }
                    settings.apiBaseURL = p.baseURL
                    settings.modelName = p.defaultModel
                }
            } footer: {
                Text("选择预设会自动填入 Base URL 和默认模型,你仍然需要填入自己的 API Key。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("API 配置") {
                LabeledContent("Base URL") {
                    TextField("https://api.deepseek.com/v1", text: $settings.apiBaseURL)
                        .textFieldStyle(.roundedBorder)
                        .frame(minWidth: 320)
                }

                LabeledContent("API Key") {
                    HStack(spacing: 6) {
                        Group {
                            if showAPIKey {
                                TextField("sk-...", text: $settings.apiKey)
                            } else {
                                SecureField("sk-...", text: $settings.apiKey)
                            }
                        }
                        .textFieldStyle(.roundedBorder)
                        .frame(minWidth: 280)

                        Button {
                            showAPIKey.toggle()
                        } label: {
                            Image(systemName: showAPIKey ? "eye.slash" : "eye")
                        }
                        .buttonStyle(.borderless)
                        .help(showAPIKey ? "隐藏" : "显示")
                    }
                }

                LabeledContent("模型名") {
                    TextField("deepseek-chat", text: $settings.modelName)
                        .textFieldStyle(.roundedBorder)
                        .frame(minWidth: 320)
                }

                LabeledContent("温度 (\(String(format: "%.1f", settings.temperature)))") {
                    Slider(value: $settings.temperature, in: 0...1.5, step: 0.1)
                        .frame(width: 220)
                }
            }

            Section("自定义系统提示词(可选)") {
                TextEditor(text: $settings.customSystemPrompt)
                    .font(.system(size: 12, design: .monospaced))
                    .frame(minHeight: 80)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(Color.gray.opacity(0.3))
                    )
                Text("留空则使用默认翻译提示词。可填入如「翻译为口语化中文,保留专有名词原文」等。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                HStack(spacing: 12) {
                    Button {
                        Task { await runTest() }
                    } label: {
                        if testState == .running {
                            HStack(spacing: 6) {
                                ProgressView().controlSize(.small)
                                Text("测试中…")
                            }
                        } else {
                            Label("测试连接", systemImage: "bolt.horizontal")
                        }
                    }
                    .disabled(testState == .running)

                    statusLabel
                }
            }
        }
        .formStyle(.grouped)
        .padding(.top, 6)
    }

    @ViewBuilder
    private var statusLabel: some View {
        switch testState {
        case .idle:
            EmptyView()
        case .running:
            EmptyView()
        case .success(let msg):
            Label(msg, systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .font(.callout)
        case .failure(let msg):
            Label(msg, systemImage: "xmark.octagon.fill")
                .foregroundStyle(.red)
                .font(.callout)
                .lineLimit(3)
        }
    }

    private func runTest() async {
        testState = .running
        let svc = TranslationService(
            apiBaseURL: settings.apiBaseURL,
            apiKey: settings.apiKey,
            modelName: settings.modelName,
            systemPrompt: "You are a helpful assistant. Reply with exactly the word: OK",
            temperature: 0
        )
        do {
            let result = try await svc.translate(text: "ping")
            testState = .success("连通正常,模型回复:\(result.prefix(40))")
        } catch {
            testState = .failure(error.localizedDescription)
        }
    }

    // MARK: - OCR 配置

    private var ocrTab: some View {
        Form {
            Section("识别语言(按优先级排列,英文逗号分隔)") {
                TextField("zh-Hans,en-US", text: $settings.ocrLanguagesRaw)
                    .textFieldStyle(.roundedBorder)

                HStack {
                    Button("中英") { settings.ocrLanguagesRaw = "zh-Hans,en-US" }
                    Button("仅英文") { settings.ocrLanguagesRaw = "en-US" }
                    Button("仅中文") { settings.ocrLanguagesRaw = "zh-Hans" }
                    Button("中英日韩") { settings.ocrLanguagesRaw = "zh-Hans,en-US,ja-JP,ko-KR" }
                }

                Text("常用代码:zh-Hans(简中)、zh-Hant(繁中)、en-US(英)、ja-JP(日)、ko-KR(韩)、fr-FR、de-DE 等。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("当前系统支持的识别语言") {
                let supported = OCRService.supportedLanguages()
                if supported.isEmpty {
                    Text("无法获取系统支持的语言列表")
                        .foregroundStyle(.secondary)
                } else {
                    Text(supported.joined(separator: ", "))
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }
        }
        .formStyle(.grouped)
        .padding(.top, 6)
    }

    // MARK: - 关于

    private var aboutTab: some View {
        VStack(spacing: 16) {
            Image(systemName: "text.viewfinder")
                .font(.system(size: 72))
                .foregroundStyle(.tint)
            Text("OCR 翻译")
                .font(.title.bold())
            Text("基于 Apple Vision 的离线 OCR + 自定义 AI 翻译")
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 6) {
                Label("OCR 完全在本地完成,不上传任何图片", systemImage: "lock.shield")
                Label("翻译通过你自己配置的 AI API 进行", systemImage: "key.horizontal")
                Label("API Key 安全保存在系统钥匙串中", systemImage: "key.fill")
                Label("支持任意 OpenAI 兼容协议服务商", systemImage: "globe")
            }
            .font(.callout)
            .padding(.top, 8)
            Spacer()
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
