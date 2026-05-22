import Carbon.HIToolbox
import AppKit

/// Carbon 全局热键,应用常驻后台时仍可触发
final class GlobalHotKeyManager {
    static let shared = GlobalHotKeyManager()

    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private var handler: (() -> Void)?

    private static let signature: OSType = 0x4F435254 // 'OCRT'
    private static let hotKeyID: UInt32 = 1

    private(set) var isRegistered = false

    private init() {}

    @discardableResult
    func register(keyCode: UInt32, modifiers: UInt32, handler: @escaping () -> Void) -> Bool {
        unregister()
        self.handler = handler
        installEventHandlerIfNeeded()

        let id = EventHotKeyID(signature: Self.signature, id: Self.hotKeyID)
        let status = RegisterEventHotKey(keyCode, modifiers, id,
                                         GetApplicationEventTarget(), 0, &hotKeyRef)
        isRegistered = (status == noErr)
        return isRegistered
    }

    func unregister() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
        isRegistered = false
    }

    private func installEventHandlerIfNeeded() {
        guard eventHandlerRef == nil else { return }
        let ptr = Unmanaged.passUnretained(self).toOpaque()
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, eventRef, userData in
            guard let userData, let eventRef else { return noErr }
            let mgr = Unmanaged<GlobalHotKeyManager>.fromOpaque(userData).takeUnretainedValue()
            var hkID = EventHotKeyID()
            GetEventParameter(eventRef, EventParamName(kEventParamDirectObject),
                              EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &hkID)
            if hkID.id == GlobalHotKeyManager.hotKeyID, let handler = mgr.handler {
                DispatchQueue.main.async { handler() }
            }
            return noErr
        }, 1, &spec, ptr, &eventHandlerRef)
    }
}

enum HotkeyDisplay {
    static func string(keyCode: UInt32, modifiers: UInt32) -> String {
        var s = ""
        if modifiers & UInt32(controlKey) != 0 { s += "⌃" }
        if modifiers & UInt32(optionKey)  != 0 { s += "⌥" }
        if modifiers & UInt32(shiftKey)   != 0 { s += "⇧" }
        if modifiers & UInt32(cmdKey)     != 0 { s += "⌘" }
        s += keyName(for: keyCode)
        return s
    }

    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var r: UInt32 = 0
        if flags.contains(.command) { r |= UInt32(cmdKey) }
        if flags.contains(.shift)   { r |= UInt32(shiftKey) }
        if flags.contains(.option)  { r |= UInt32(optionKey) }
        if flags.contains(.control) { r |= UInt32(controlKey) }
        return r
    }

    static func keyName(for code: UInt32) -> String {
        let map: [UInt32: String] = [
            18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5",
            0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G",
            49: "Space", 53: "Esc", 36: "↩",
            122: "F1", 120: "F2", 99: "F3", 118: "F4"
        ]
        return map[code] ?? "Key\(code)"
    }
}
