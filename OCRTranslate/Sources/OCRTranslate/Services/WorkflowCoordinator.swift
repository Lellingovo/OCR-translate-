import AppKit
import SwiftUI

/// 热键触发的完整流水线: 截图 → OCR → 翻译 → 弹窗
@MainActor
final class WorkflowCoordinator: ObservableObject {
    static let shared = WorkflowCoordinator()

    @Published private(set) var phase: Phase = .idle

    enum Phase: Equatable {
        case idle
        case capturing
        case recognizing
        case translating
        case done
        case failed(String)
    }

    private init() {}

    /// 由全局热键或菜单触发
    func startHotkeyWorkflow() {
        switch phase {
        case .capturing, .recognizing, .translating: return
        default: break
        }
        Task { await run() }
    }

    private func run() async {
        phase = .capturing
        ResultPanelController.shared.showLoading()

        // 收起自身窗口,避免挡住选区
        for window in NSApp.windows where window.isVisible {
            window.orderOut(nil)
        }
        try? await Task.sleep(nanoseconds: 200_000_000)

        guard let image = await ScreenCaptureService.captureInteractive() else {
            phase = .idle
            ResultPanelController.shared.dismiss()
            return
        }

        phase = .recognizing
        ResultPanelController.shared.update(phase: .recognizing, ocr: nil, translation: nil, error: nil)

        let settings = AppSettings.shared
        let langs = settings.ocrLanguages.isEmpty ? ["zh-Hans", "en-US"] : settings.ocrLanguages

        let ocrText: String
        do {
            ocrText = try await OCRService.recognize(image: image, languages: langs)
        } catch {
            phase = .failed(error.localizedDescription)
            ResultPanelController.shared.showError(error.localizedDescription)
            phase = .idle
            return
        }

        // OCR 一旦成功,原文必定可见;后续翻译失败不影响展示
        ResultPanelController.shared.update(
            phase: settings.autoTranslate ? .translating : .done,
            ocr: ocrText, translation: nil, error: nil
        )

        if settings.autoTranslate {
            phase = .translating
            do {
                let translation = try await translate(text: ocrText, settings: settings)
                phase = .done
                ResultPanelController.shared.showResult(ocr: ocrText, translation: translation)
            } catch {
                phase = .done
                ResultPanelController.shared.showResultWithTranslationError(
                    ocr: ocrText, error: error.localizedDescription
                )
            }
        } else {
            phase = .done
            ResultPanelController.shared.showResult(ocr: ocrText, translation: nil)
        }
        phase = .idle
    }

    private func translate(text: String, settings: AppSettings) async throws -> String {
        // 根据 OCR 文本自动判断方向: 中文 → 英文,其他 → 中文。
        // 用户在设置里手动指定的源/目标语言会被这里的智能方向覆盖。
        let direction = LanguageDetector.autoDirection(for: text)
        let prompt = settings.systemPrompt(sourceLang: direction.source,
                                           targetLang: direction.target)

        let svc = TranslationService(
            apiBaseURL: settings.apiBaseURL,
            apiKey: settings.apiKey,
            modelName: settings.modelName,
            systemPrompt: prompt,
            temperature: settings.temperature
        )
        return try await svc.translate(text: text)
    }
}

private extension WorkflowCoordinator.Phase {
    var isTerminal: Bool {
        switch self {
        case .done, .failed: return true
        default: return false
        }
    }
}
