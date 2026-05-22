import AppKit

/// 打开设置窗口的统一入口
@MainActor
enum SettingsOpener {
    static func open() {
        SettingsWindowController.shared.open()
    }
}
