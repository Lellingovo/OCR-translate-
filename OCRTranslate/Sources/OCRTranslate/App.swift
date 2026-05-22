import SwiftUI
import AppKit

@main
struct OCRTranslateApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    var body: some Scene {
        // 菜单栏常驻,不显示 Dock 图标
        MenuBarExtra("OCR 翻译", systemImage: "text.viewfinder") {
            MenuBarMenuView()
        }
        .menuBarExtraStyle(.menu)

        // 设置窗口由 SettingsWindowController 独立管理 (菜单栏 App 无法用 Settings Scene)

        // 可选:完整主窗口 (从菜单打开)
        WindowGroup(id: "main") {
            ContentView()
                .frame(minWidth: 900, minHeight: 560)
        }
        .commands {
            CommandGroup(replacing: .newItem) { }
        }
    }
}

// MARK: - 菜单栏下拉

struct MenuBarMenuView: View {
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("截图识别翻译 (\(settings.hotkeyDisplayString))") {
            WorkflowCoordinator.shared.startHotkeyWorkflow()
        }

        Divider()

        Button("打开主窗口…") {
            openMainWindow()
        }

        Button("设置…") {
            SettingsOpener.open()
        }
        .keyboardShortcut(",")

        Divider()

        Button("退出") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }

    private func openMainWindow() {
        openWindow(id: "main")
        NSApp.activate(ignoringOtherApps: true)
    }
}

// MARK: - AppDelegate

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // 后台常驻,关闭所有窗口也不退出
        NSApp.setActivationPolicy(.accessory)

        AppSettings.shared.applyHotkeyRegistration()

        // 监听热键配置变更
        NotificationCenter.default.addObserver(
            forName: .hotkeySettingsChanged,
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in
                AppSettings.shared.applyHotkeyRegistration()
            }
        }

        // 启动时不弹出主窗口,仅菜单栏常驻
        DispatchQueue.main.async {
            for window in NSApp.windows {
                window.orderOut(nil)
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

extension Notification.Name {
    static let hotkeySettingsChanged = Notification.Name("hotkeySettingsChanged")
    static let ocrCaptureScreen = Notification.Name("ocrCaptureScreen")
    static let ocrOpenFile = Notification.Name("ocrOpenFile")
    static let ocrPasteImage = Notification.Name("ocrPasteImage")
    static let ocrTranslate = Notification.Name("ocrTranslate")
}
