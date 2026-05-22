import SwiftUI
import AppKit
import Carbon.HIToolbox

/// 点击后录制下一次按键组合
struct HotkeyRecorderView: View {
    @ObservedObject var settings: AppSettings
    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 12) {
            Text(settings.hotkeyDisplayString)
                .font(.system(.body, design: .monospaced))
                .frame(minWidth: 100, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .controlBackgroundColor)))

            Button(isRecording ? "按下快捷键…" : "更改") {
                if isRecording { stopRecording() } else { startRecording() }
            }

            Button("恢复 ⌘1") {
                settings.hotkeyKeyCode = 18
                settings.hotkeyModifiers = UInt32(cmdKey)
                notifyChanged()
            }
        }
        .onDisappear { stopRecording() }
    }

    private func startRecording() {
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { // Esc 取消
                stopRecording()
                return nil
            }
            let mods = HotkeyDisplay.carbonModifiers(from: event.modifierFlags.intersection(.deviceIndependentFlagsMask))
            guard mods != 0 else { return nil } // 必须带修饰键

            settings.hotkeyKeyCode = UInt32(event.keyCode)
            settings.hotkeyModifiers = mods
            notifyChanged()
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        isRecording = false
        if let m = monitor {
            NSEvent.removeMonitor(m)
            monitor = nil
        }
    }

    private func notifyChanged() {
        NotificationCenter.default.post(name: .hotkeySettingsChanged, object: nil)
    }
}
