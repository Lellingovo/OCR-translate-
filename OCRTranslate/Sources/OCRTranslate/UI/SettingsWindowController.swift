import AppKit
import SwiftUI

/// 独立设置窗口 (不依赖 SwiftUI Settings Scene,菜单栏 App 也能稳定打开)
@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    static let shared = SettingsWindowController()

    private var window: NSWindow?
    private var hostingView: NSHostingView<SettingsView>?

    private override init() {
        super.init()
    }

    func open() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)

        if let window {
            window.makeKeyAndOrderFront(nil)
            window.center()
            return
        }

        let content = SettingsView()
        let host = NSHostingView(rootView: content)
        host.frame = NSRect(x: 0, y: 0, width: 640, height: 540)

        let w = NSWindow(
            contentRect: host.frame,
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        w.title = "OCR 翻译 — 设置"
        w.identifier = NSUserInterfaceItemIdentifier("OCRTranslate.SettingsWindow")
        w.contentView = host
        w.delegate = self
        w.isReleasedWhenClosed = false
        w.center()
        w.makeKeyAndOrderFront(nil)

        hostingView = host
        window = w
    }

    func close() {
        window?.close()
    }

    // MARK: NSWindowDelegate

    func windowWillClose(_ notification: Notification) {
        guard let closing = notification.object as? NSWindow,
              closing === window else { return }
        window = nil
        hostingView = nil

        DispatchQueue.main.async {
            let hasOther = NSApp.windows.contains {
                $0.isVisible && $0.canBecomeMain && $0 !== closing
            }
            if !hasOther {
                NSApp.setActivationPolicy(.accessory)
            }
        }
    }
}
