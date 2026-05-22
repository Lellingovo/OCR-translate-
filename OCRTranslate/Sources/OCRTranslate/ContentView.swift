import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject private var settings = AppSettings.shared

    @State private var image: NSImage?
    @State private var ocrText: String = ""
    @State private var translatedText: String = ""
    @State private var isOCRRunning: Bool = false
    @State private var isTranslating: Bool = false
    @State private var errorMessage: String?
    @State private var isDropTargeted: Bool = false
    @State private var copiedFlash: CopiedFlash = .none

    private enum CopiedFlash { case none, ocr, translation }

    var body: some View {
        HSplitView {
            imagePanel
                .frame(minWidth: 320, idealWidth: 420)

            VSplitView {
                ocrPanel
                    .frame(minHeight: 160)
                translationPanel
                    .frame(minHeight: 160)
            }
            .frame(minWidth: 440)
        }
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button {
                    Task { await captureScreen() }
                } label: {
                    Label("截图识别", systemImage: "scissors")
                }
                .help("拖选屏幕区域并自动识别 (⌘⇧1)")

                Button {
                    selectImageFile()
                } label: {
                    Label("打开图片", systemImage: "photo")
                }
                .help("从本地选择图片 (⌘O)")

                Button {
                    pasteFromClipboard()
                } label: {
                    Label("剪贴板", systemImage: "doc.on.clipboard")
                }
                .help("识别剪贴板中的图片 (⌘⇧V)")
            }

            ToolbarItem(placement: .primaryAction) {
                Button {
                    openSettings()
                } label: {
                    Label("设置", systemImage: "gearshape")
                }
                .help("API 配置 (⌘,)")
            }
        }
        .navigationTitle("OCR 翻译")
        .alert("出错了",
               isPresented: Binding(get: { errorMessage != nil },
                                    set: { if !$0 { errorMessage = nil } })) {
            Button("好") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .onReceive(NotificationCenter.default.publisher(for: .ocrCaptureScreen)) { _ in
            Task { await captureScreen() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .ocrOpenFile)) { _ in
            selectImageFile()
        }
        .onReceive(NotificationCenter.default.publisher(for: .ocrPasteImage)) { _ in
            pasteFromClipboard()
        }
        .onReceive(NotificationCenter.default.publisher(for: .ocrTranslate)) { _ in
            Task { await runTranslate() }
        }
    }

    // MARK: - 图片面板

    private var imagePanel: some View {
        VStack(spacing: 0) {
            HStack {
                Text("图片")
                    .font(.headline)
                Spacer()
                if image != nil {
                    Button("清除") {
                        image = nil
                        ocrText = ""
                        translatedText = ""
                    }
                    .buttonStyle(.borderless)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider()

            ZStack {
                Color(NSColor.textBackgroundColor).opacity(0.35)

                if let image {
                    ScrollView([.horizontal, .vertical]) {
                        Image(nsImage: image)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .padding(12)
                    }
                } else {
                    placeholder
                }

                if isDropTargeted {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.accentColor,
                                      style: StrokeStyle(lineWidth: 2, dash: [8, 4]))
                        .padding(8)
                        .allowsHitTesting(false)
                }
            }
            .onDrop(of: [.fileURL, .image, .png, .jpeg, .tiff, .heic],
                    isTargeted: $isDropTargeted) { providers in
                handleDrop(providers: providers)
            }
        }
    }

    private var placeholder: some View {
        VStack(spacing: 16) {
            Image(systemName: "photo.badge.arrow.down")
                .font(.system(size: 56))
                .foregroundStyle(.tertiary)
            Text("拖入图片,粘贴 (⌘⇧V),\n或点击工具栏「截图识别」")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            HStack(spacing: 8) {
                Button {
                    Task { await captureScreen() }
                } label: {
                    Label("截图识别", systemImage: "scissors")
                }
                .controlSize(.large)
                .buttonStyle(.borderedProminent)

                Button {
                    selectImageFile()
                } label: {
                    Label("打开图片", systemImage: "photo")
                }
                .controlSize(.large)
            }
        }
        .padding(24)
    }

    // MARK: - OCR 面板

    private var ocrPanel: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text("识别结果")
                    .font(.headline)
                if isOCRRunning {
                    ProgressView().controlSize(.small)
                }
                Spacer()
                if copiedFlash == .ocr {
                    Label("已复制", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.caption)
                        .transition(.opacity)
                }
                Button {
                    copy(ocrText, flash: .ocr)
                } label: {
                    Label("复制", systemImage: "doc.on.doc")
                }
                .disabled(ocrText.isEmpty)
                .buttonStyle(.borderless)

                Button {
                    Task { await runOCR() }
                } label: {
                    Label("重新识别", systemImage: "arrow.clockwise")
                }
                .disabled(image == nil || isOCRRunning)
                .buttonStyle(.borderless)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider()

            TextEditor(text: $ocrText)
                .font(.system(size: 14))
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .scrollContentBackground(.hidden)
                .background(Color(NSColor.textBackgroundColor))
        }
    }

    // MARK: - 翻译面板

    private var translationPanel: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text("翻译")
                    .font(.headline)

                Picker("", selection: $settings.sourceLanguage) {
                    ForEach(LanguageOptions.translationSources, id: \.code) { item in
                        Text(item.label).tag(item.code)
                    }
                }
                .labelsHidden()
                .frame(width: 130)

                Image(systemName: "arrow.right")
                    .foregroundStyle(.secondary)

                Picker("", selection: $settings.targetLanguage) {
                    ForEach(LanguageOptions.translationTargets, id: \.code) { item in
                        Text(item.label).tag(item.code)
                    }
                }
                .labelsHidden()
                .frame(width: 130)

                Spacer()

                if copiedFlash == .translation {
                    Label("已复制", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.caption)
                        .transition(.opacity)
                }

                Button {
                    Task { await runTranslate() }
                } label: {
                    if isTranslating {
                        HStack(spacing: 4) {
                            ProgressView().controlSize(.small)
                            Text("翻译中")
                        }
                    } else {
                        Label("翻译", systemImage: "globe")
                    }
                }
                .disabled(ocrText.isEmpty || isTranslating)
                .keyboardShortcut(.return, modifiers: [.command])

                Button {
                    copy(translatedText, flash: .translation)
                } label: {
                    Label("复制", systemImage: "doc.on.doc")
                }
                .disabled(translatedText.isEmpty)
                .buttonStyle(.borderless)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider()

            TextEditor(text: $translatedText)
                .font(.system(size: 14))
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .scrollContentBackground(.hidden)
                .background(Color(NSColor.textBackgroundColor))
        }
    }

    // MARK: - 操作

    private func captureScreen() async {
        // 临时隐藏自身窗口,避免遮挡
        let win = NSApp.keyWindow
        win?.orderOut(nil)
        defer { win?.makeKeyAndOrderFront(nil) }

        // 给 macOS 一点时间收起窗口
        try? await Task.sleep(nanoseconds: 250_000_000)

        guard let img = await ScreenCaptureService.captureInteractive() else { return }
        await setImageAndRunPipeline(img)
    }

    private func selectImageFile() {
        let panel = NSOpenPanel()
        var types: [UTType] = [.image, .png, .jpeg, .tiff, .bmp, .gif, .heic]
        if let webp = UTType("org.webmproject.webp") { types.append(webp) }
        panel.allowedContentTypes = types
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.title = "选择要识别的图片"

        if panel.runModal() == .OK,
           let url = panel.url,
           let img = NSImage(contentsOf: url) {
            Task { await setImageAndRunPipeline(img) }
        }
    }

    private func pasteFromClipboard() {
        if let img = ScreenCaptureService.imageFromPasteboard() {
            Task { await setImageAndRunPipeline(img) }
        } else {
            errorMessage = "剪贴板中没有图片"
        }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }

        if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                var url: URL?
                if let data = item as? Data {
                    url = URL(dataRepresentation: data, relativeTo: nil)
                } else if let u = item as? URL {
                    url = u
                }
                guard let url, let img = NSImage(contentsOf: url) else { return }
                Task { @MainActor in await setImageAndRunPipeline(img) }
            }
            return true
        }

        if provider.canLoadObject(ofClass: NSImage.self) {
            _ = provider.loadObject(ofClass: NSImage.self) { reading, _ in
                guard let img = reading as? NSImage else { return }
                Task { @MainActor in await setImageAndRunPipeline(img) }
            }
            return true
        }
        return false
    }

    @MainActor
    private func setImageAndRunPipeline(_ img: NSImage) async {
        self.image = img
        self.ocrText = ""
        self.translatedText = ""
        await runOCR()
        if settings.autoTranslate, !ocrText.isEmpty {
            await runTranslate()
        }
    }

    private func runOCR() async {
        guard let image else { return }
        isOCRRunning = true
        defer { isOCRRunning = false }
        do {
            let langs = settings.ocrLanguages.isEmpty ? ["zh-Hans", "en-US"] : settings.ocrLanguages
            let text = try await OCRService.recognize(image: image, languages: langs)
            ocrText = text
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func runTranslate() async {
        let text = ocrText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        isTranslating = true
        defer { isTranslating = false }

        let svc = TranslationService(
            apiBaseURL: settings.apiBaseURL,
            apiKey: settings.apiKey,
            modelName: settings.modelName,
            systemPrompt: settings.systemPrompt(sourceLang: settings.sourceLanguage,
                                                targetLang: settings.targetLanguage),
            temperature: settings.temperature
        )
        do {
            let result = try await svc.translate(text: text)
            translatedText = result
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func copy(_ text: String, flash: CopiedFlash) {
        guard !text.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        withAnimation(.easeInOut(duration: 0.2)) {
            copiedFlash = flash
        }
        Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            await MainActor.run {
                withAnimation { copiedFlash = .none }
            }
        }
    }

    private func openSettings() {
        if #available(macOS 14, *) {
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        } else {
            NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
        }
    }
}
