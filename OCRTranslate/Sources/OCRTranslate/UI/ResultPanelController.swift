import AppKit
import SwiftUI

/// 悬浮结果面板 (非模态,可拖动)
@MainActor
final class ResultPanelController {
    static let shared = ResultPanelController()

    private var panel: NSPanel?
    private var hostingView: NSHostingView<ResultPopupView>?
    private let viewModel = ResultPopupViewModel()

    private init() {}

    func showLoading() {
        viewModel.reset()
        viewModel.phase = .capturing
        present()
    }

    func update(phase: ResultPopupViewModel.WorkPhase,
                ocr: String?, translation: String?, error: String?) {
        viewModel.phase = phase
        viewModel.ocrText = ocr ?? viewModel.ocrText
        viewModel.translatedText = translation ?? viewModel.translatedText
        viewModel.errorMessage = error
        hostingView?.rootView = ResultPopupView(viewModel: viewModel)
    }

    func showResult(ocr: String, translation: String?) {
        viewModel.phase = .done
        viewModel.ocrText = ocr
        viewModel.translatedText = translation ?? ""
        viewModel.errorMessage = nil
        hostingView?.rootView = ResultPopupView(viewModel: viewModel)
        panel?.orderFrontRegardless()
    }

    /// OCR 成功但翻译失败:保留原文,仅把错误显示在底部
    func showResultWithTranslationError(ocr: String, error: String) {
        viewModel.phase = .done
        viewModel.ocrText = ocr
        viewModel.translatedText = ""
        viewModel.errorMessage = error
        hostingView?.rootView = ResultPopupView(viewModel: viewModel)
        panel?.orderFrontRegardless()
    }

    func showError(_ message: String) {
        viewModel.phase = .failed
        viewModel.errorMessage = message
        hostingView?.rootView = ResultPopupView(viewModel: viewModel)
        panel?.orderFrontRegardless()
    }

    func dismiss() {
        panel?.orderOut(nil)
    }

    private func present() {
        if panel == nil {
            let p = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 480, height: 360),
                styleMask: [.titled, .closable, .resizable, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            p.isFloatingPanel = true
            p.level = .floating
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            p.title = "OCR 翻译"
            p.isMovableByWindowBackground = true
            p.hidesOnDeactivate = false
            p.becomesKeyOnlyIfNeeded = true

            let host = NSHostingView(rootView: ResultPopupView(viewModel: viewModel))
            host.frame = p.contentView?.bounds ?? .zero
            host.autoresizingMask = [.width, .height]
            p.contentView = host
            hostingView = host
            panel = p
        } else {
            hostingView?.rootView = ResultPopupView(viewModel: viewModel)
        }

        // 出现在鼠标附近
        let mouse = NSEvent.mouseLocation
        let size = panel?.frame.size ?? NSSize(width: 480, height: 360)
        var origin = NSPoint(x: mouse.x - size.width / 2, y: mouse.y - size.height - 24)
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main {
            let f = screen.visibleFrame
            origin.x = max(f.minX, min(origin.x, f.maxX - size.width))
            origin.y = max(f.minY, min(origin.y, f.maxY - size.height))
        }
        panel?.setFrameOrigin(origin)
        panel?.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
    }
}

// MARK: - ViewModel & View

@MainActor
final class ResultPopupViewModel: ObservableObject {
    enum WorkPhase {
        case capturing, recognizing, translating, done, failed
    }

    @Published var phase: WorkPhase = .capturing
    @Published var ocrText: String = ""
    @Published var translatedText: String = ""
    @Published var errorMessage: String?
    @Published var copied: CopiedKind = .none

    enum CopiedKind { case none, ocr, translation }

    func reset() {
        phase = .capturing
        ocrText = ""
        translatedText = ""
        errorMessage = nil
        copied = .none
    }

    var statusText: String {
        switch phase {
        case .capturing:    return "请拖选屏幕区域…"
        case .recognizing:  return "正在识别文字…"
        case .translating:  return "正在翻译…"
        case .done:         return "完成"
        case .failed:       return "出错"
        }
    }

    var isBusy: Bool {
        switch phase {
        case .capturing, .recognizing, .translating: return true
        default: return false
        }
    }
}

struct ResultPopupView: View {
    @ObservedObject var viewModel: ResultPopupViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            content
            if viewModel.errorMessage != nil {
                Divider()
                errorBanner
            }
            Divider()
            footer
        }
        .frame(minWidth: 420, minHeight: 260)
    }

    private var header: some View {
        HStack(spacing: 8) {
            if viewModel.isBusy {
                ProgressView().controlSize(.small)
            }
            Text(viewModel.statusText)
                .font(.headline)
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.phase == .failed,
           viewModel.ocrText.isEmpty,
           viewModel.translatedText.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(viewModel.errorMessage ?? "出错了")
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !viewModel.ocrText.isEmpty {
                        section(title: "识别原文", text: viewModel.ocrText, copy: .ocr)
                    }
                    if !viewModel.translatedText.isEmpty {
                        section(title: "翻译", text: viewModel.translatedText, copy: .translation)
                    }
                    if viewModel.ocrText.isEmpty && viewModel.translatedText.isEmpty && viewModel.isBusy {
                        Text("处理中,请稍候…")
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(14)
                .textSelection(.enabled)
            }
        }
    }

    private func section(title: String, text: String, copy: ResultPopupViewModel.CopiedKind) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.subheadline.bold()).foregroundStyle(.secondary)
                Spacer()
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                    viewModel.copied = copy
                    Task {
                        try? await Task.sleep(nanoseconds: 1_200_000_000)
                        await MainActor.run { viewModel.copied = .none }
                    }
                } label: {
                    Label(viewModel.copied == copy ? "已复制" : "复制",
                          systemImage: viewModel.copied == copy ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(.borderless)
                .font(.caption)
            }
            Text(text)
                .font(.system(size: 14))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var errorBanner: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 4) {
                Text(viewModel.errorMessage ?? "")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if (viewModel.errorMessage ?? "").contains("配置") {
                    Button("打开设置配置 API") {
                        SettingsOpener.open()
                    }
                    .controlSize(.small)
                }
            }
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.08))
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Button {
                SettingsOpener.open()
            } label: {
                Label("设置", systemImage: "gearshape")
            }
            .buttonStyle(.borderless)
            .font(.callout)
            Spacer()
            Button("关闭") {
                ResultPanelController.shared.dismiss()
            }
            .keyboardShortcut(.escape, modifiers: [])
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}
