import Foundation
import SwiftUI
import Carbon.HIToolbox

@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    @Published var apiBaseURL: String {
        didSet { defaults.set(apiBaseURL, forKey: Keys.apiBaseURL) }
    }
    @Published var modelName: String {
        didSet { defaults.set(modelName, forKey: Keys.modelName) }
    }
    @Published var sourceLanguage: String {
        didSet { defaults.set(sourceLanguage, forKey: Keys.sourceLanguage) }
    }
    @Published var targetLanguage: String {
        didSet { defaults.set(targetLanguage, forKey: Keys.targetLanguage) }
    }
    @Published var ocrLanguagesRaw: String {
        didSet { defaults.set(ocrLanguagesRaw, forKey: Keys.ocrLanguagesRaw) }
    }
    @Published var customSystemPrompt: String {
        didSet { defaults.set(customSystemPrompt, forKey: Keys.customSystemPrompt) }
    }
    @Published var temperature: Double {
        didSet { defaults.set(temperature, forKey: Keys.temperature) }
    }
    @Published var autoTranslate: Bool {
        didSet { defaults.set(autoTranslate, forKey: Keys.autoTranslate) }
    }
    @Published var apiKey: String {
        didSet { KeychainHelper.shared.save(apiKey, for: "OCRTranslate.APIKey") }
    }
    /// Carbon 键码,默认 18 = 数字键 1
    @Published var hotkeyKeyCode: UInt32 {
        didSet { defaults.set(Int(hotkeyKeyCode), forKey: Keys.hotkeyKeyCode) }
    }
    @Published var hotkeyModifiers: UInt32 {
        didSet { defaults.set(Int(hotkeyModifiers), forKey: Keys.hotkeyModifiers) }
    }

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let apiBaseURL = "apiBaseURL"
        static let modelName = "modelName"
        static let sourceLanguage = "sourceLanguage"
        static let targetLanguage = "targetLanguage"
        static let ocrLanguagesRaw = "ocrLanguagesRaw"
        static let customSystemPrompt = "customSystemPrompt"
        static let temperature = "temperature"
        static let autoTranslate = "autoTranslate"
        static let hotkeyKeyCode = "hotkeyKeyCode"
        static let hotkeyModifiers = "hotkeyModifiers"
    }

    var hotkeyDisplayString: String {
        HotkeyDisplay.string(keyCode: hotkeyKeyCode, modifiers: hotkeyModifiers)
    }

    private init() {
        self.apiBaseURL = defaults.string(forKey: Keys.apiBaseURL) ?? "https://api.deepseek.com/v1"
        self.modelName = defaults.string(forKey: Keys.modelName) ?? "deepseek-chat"
        self.sourceLanguage = defaults.string(forKey: Keys.sourceLanguage) ?? "auto"
        self.targetLanguage = defaults.string(forKey: Keys.targetLanguage) ?? "zh-Hans"
        self.ocrLanguagesRaw = defaults.string(forKey: Keys.ocrLanguagesRaw) ?? "zh-Hans,en-US"
        self.customSystemPrompt = defaults.string(forKey: Keys.customSystemPrompt) ?? ""
        if defaults.object(forKey: Keys.temperature) == nil {
            self.temperature = 0.2
        } else {
            self.temperature = defaults.double(forKey: Keys.temperature)
        }
        if defaults.object(forKey: Keys.autoTranslate) == nil {
            self.autoTranslate = true
        } else {
            self.autoTranslate = defaults.bool(forKey: Keys.autoTranslate)
        }
        self.apiKey = KeychainHelper.shared.read(for: "OCRTranslate.APIKey") ?? ""
        if let kc = defaults.object(forKey: Keys.hotkeyKeyCode) as? Int {
            self.hotkeyKeyCode = UInt32(kc)
        } else {
            self.hotkeyKeyCode = 18 // 数字 1
        }
        if let mod = defaults.object(forKey: Keys.hotkeyModifiers) as? Int {
            self.hotkeyModifiers = UInt32(mod)
        } else {
            self.hotkeyModifiers = UInt32(cmdKey) // ⌘
        }
    }

    func applyHotkeyRegistration() {
        let ok = GlobalHotKeyManager.shared.register(
            keyCode: hotkeyKeyCode,
            modifiers: hotkeyModifiers
        ) {
            Task { @MainActor in
                WorkflowCoordinator.shared.startHotkeyWorkflow()
            }
        }
        if !ok {
            NSLog("[OCRTranslate] 全局热键注册失败,可能被其他应用占用")
        }
    }

    var ocrLanguages: [String] {
        ocrLanguagesRaw
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    func systemPrompt(sourceLang: String, targetLang: String) -> String {
        let trimmed = customSystemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }

        let srcLabel = sourceLang == "auto"
            ? "the automatically detected source language"
            : "\(LanguageOptions.label(for: sourceLang)) (\(sourceLang))"
        let tgtLabel = "\(LanguageOptions.label(for: targetLang)) (\(targetLang))"

        return """
        You are a professional translator. Translate the user's input from \(srcLabel) into \(tgtLabel).
        Preserve formatting, line breaks, lists, code blocks, and inline punctuation.
        Fix obvious OCR mistakes when you can infer the correct word from context.
        Output ONLY the translated text — no explanations, no quotes, no extra prefixes.
        """
    }
}

enum LanguageOptions {
    /// 可作为目标语言的列表
    static let translationTargets: [(code: String, label: String)] = [
        ("zh-Hans", "中文(简体)"),
        ("zh-Hant", "中文(繁體)"),
        ("en",      "English"),
        ("ja",      "日本語"),
        ("ko",      "한국어"),
        ("fr",      "Français"),
        ("de",      "Deutsch"),
        ("es",      "Español"),
        ("ru",      "Русский"),
        ("pt",      "Português"),
        ("it",      "Italiano"),
        ("vi",      "Tiếng Việt"),
        ("th",      "ภาษาไทย"),
        ("ar",      "العربية")
    ]

    /// 源语言列表(多了一个自动检测)
    static let translationSources: [(code: String, label: String)] = {
        var list: [(code: String, label: String)] = [("auto", "自动检测")]
        list.append(contentsOf: translationTargets)
        return list
    }()

    static func label(for code: String) -> String {
        if code == "auto" { return "auto-detected language" }
        return translationTargets.first(where: { $0.code == code })?.label ?? code
    }
}
