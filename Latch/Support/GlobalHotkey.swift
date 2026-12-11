import AppKit
import Carbon.HIToolbox
import Observation
import SwiftUI

/// A user-configurable, system-wide summon shortcut for Latch.
///
/// Uses Carbon's `RegisterEventHotKey`, which needs no Accessibility or Input
/// Monitoring permission and works from a sandboxed menu-bar app. Latch keeps
/// running from the menu bar (especially with Launch at Login enabled), so the
/// shortcut is live whenever the user is logged in.
@MainActor
@Observable
final class GlobalHotkey {
    /// Shared instance. The Carbon callback routes through this instance, so
    /// the whole app (scenes and settings) talks to the same object.
    static let shared = GlobalHotkey()

    /// Whether the global shortcut is currently registered.
    var isEnabled: Bool
    /// The active shortcut combination.
    var combo: HotkeyCombo
    /// While true, the next key press (with a modifier) is recorded.
    var isRecording = false

    /// Invoked on the main actor when the registered hotkey is pressed.
    var onSummon: (@MainActor () -> Void)?

    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private var monitor: Any?

    private static let signature: OSType = 0x4C_74_63_68 // 'Ltch'

    private static let enabledKey = "globalShortcut.enabled"
    private static let keyCodeKey = "globalShortcut.keyCode"
    private static let modifiersKey = "globalShortcut.modifiers"
    private static let displayKey = "globalShortcut.display"

    init() {
        let defaults = UserDefaults.standard
        isEnabled = defaults.object(forKey: Self.enabledKey) as? Bool ?? true
        if let keyCode = defaults.object(forKey: Self.keyCodeKey) as? Int,
           let modifiers = defaults.object(forKey: Self.modifiersKey) as? Int,
           let display = defaults.string(forKey: Self.displayKey),
           keyCode > 0 {
            combo = HotkeyCombo(
                keyCode: UInt32(keyCode),
                carbonModifiers: UInt32(modifiers),
                display: display
            )
        } else {
            combo = .defaultCombo
        }
    }

    // MARK: - Registration

    /// Installs the Carbon event handler and registers the persisted shortcut.
    func start() {
        installHandler()
        applyRegistration()
    }

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: Self.enabledKey)
        applyRegistration()
    }

    func setCombo(_ combo: HotkeyCombo) {
        self.combo = combo
        UserDefaults.standard.set(Int(combo.keyCode), forKey: Self.keyCodeKey)
        UserDefaults.standard.set(Int(combo.carbonModifiers), forKey: Self.modifiersKey)
        UserDefaults.standard.set(combo.display, forKey: Self.displayKey)
        applyRegistration()
    }

    private func installHandler() {
        guard eventHandlerRef == nil else { return }
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        InstallEventHandler(
            GetApplicationEventTarget(),
            latchHotKeyCallback,
            1,
            &eventType,
            nil,
            &eventHandlerRef
        )
    }

    private func applyRegistration() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
        hotKeyRef = nil
        guard isEnabled, !combo.isEmpty else { return }

        let hotKeyID = EventHotKeyID(signature: Self.signature, id: 1)
        RegisterEventHotKey(
            UInt32(combo.keyCode),
            combo.carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
    }

    // MARK: - Summon

    func performSummon() {
        onSummon?()
    }

    /// Called from the Carbon event handler on an arbitrary thread. It hops to
    /// the main actor before touching any app state.
    nonisolated static func dispatchSummon() {
        Task { @MainActor in
            GlobalHotkey.shared.performSummon()
        }
    }

    // MARK: - Recording

    func beginRecording() {
        guard !isRecording else { return }
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            return self.handleRecordedKey(event)
        }
    }

    func cancelRecording() {
        isRecording = false
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
    }

    private func handleRecordedKey(_ event: NSEvent) -> NSEvent? {
        if event.keyCode == 53 { // Escape cancels recording
            cancelRecording()
            return nil
        }
        let modifiers = event.modifierFlags.intersection([.control, .option, .shift, .command])
        guard !modifiers.isEmpty else { return nil }
        setCombo(HotkeyCombo(event: event))
        cancelRecording()
        return nil
    }
}

/// The Carbon callback is a C function pointer, so it cannot capture Swift
/// state. It only needs to signal the shared `GlobalHotkey` on the main actor.
private let latchHotKeyCallback: EventHandlerUPP = { _, _, _ in
    GlobalHotkey.dispatchSummon()
    return noErr
}

/// A shortcut combination: an HIToolbox key code, the Carbon modifier mask, and
/// a display string suitable for Settings and menus.
struct HotkeyCombo: Equatable {
    var keyCode: UInt32
    var carbonModifiers: UInt32
    var display: String

    static let empty = HotkeyCombo(keyCode: 0, carbonModifiers: 0, display: "")

    /// ⌘⇧ Space — chosen to avoid collisions with common app shortcuts.
    static let defaultCombo = HotkeyCombo(
        keyCode: 49,             // kVK_Space
        carbonModifiers: 0x0300, // ⇧⌘
        display: "⇧⌘ Space"
    )

    var isEmpty: Bool { self == .empty }

    init(keyCode: UInt32, carbonModifiers: UInt32, display: String) {
        self.keyCode = keyCode
        self.carbonModifiers = carbonModifiers
        self.display = display
    }

    init(event: NSEvent) {
        let modifiers = event.modifierFlags.intersection([.control, .option, .shift, .command])
        keyCode = UInt32(event.keyCode)
        carbonModifiers = Self.carbonFlags(for: modifiers)
        display = Self.symbols(for: modifiers) + " " + Self.label(
            forKeyCode: event.keyCode,
            charactersIgnoringModifiers: event.charactersIgnoringModifiers
        )
    }

    static func carbonFlags(for modifiers: NSEvent.ModifierFlags) -> UInt32 {
        var flags: UInt32 = 0
        if modifiers.contains(.control) { flags |= 0x1000 }
        if modifiers.contains(.option) { flags |= 0x0800 }
        if modifiers.contains(.shift) { flags |= 0x0200 }
        if modifiers.contains(.command) { flags |= 0x0100 }
        return flags
    }

    static func symbols(for modifiers: NSEvent.ModifierFlags) -> String {
        var symbols = ""
        if modifiers.contains(.control) { symbols += "⌃" }
        if modifiers.contains(.option) { symbols += "⌥" }
        if modifiers.contains(.shift) { symbols += "⇧" }
        if modifiers.contains(.command) { symbols += "⌘" }
        return symbols
    }

    static func label(forKeyCode keyCode: UInt16, charactersIgnoringModifiers: String?) -> String {
        switch keyCode {
        case 49: return "Space"
        case 48: return "Tab"
        case 36: return "Return"
        case 53: return "Esc"
        case 51: return "Delete"
        case 123: return "Left Arrow"
        case 124: return "Right Arrow"
        case 125: return "Down Arrow"
        case 126: return "Up Arrow"
        case 122: return "F1"
        case 120: return "F2"
        case 99: return "F3"
        case 118: return "F4"
        case 96: return "F5"
        case 97: return "F6"
        case 98: return "F7"
        case 100: return "F8"
        case 101: return "F9"
        case 109: return "F10"
        case 103: return "F11"
        case 111: return "F12"
        case 105: return "F13"
        case 107: return "F14"
        case 113: return "F15"
        case 106: return "F16"
        case 64: return "F17"
        case 79: return "F18"
        case 80: return "F19"
        case 90: return "F20"
        default:
            if let character = charactersIgnoringModifiers, character.count == 1 {
                return character.uppercased()
            }
            return "Key \(keyCode)"
        }
    }
}

/// Routes "open the library window" requests from the global shortcut. SwiftUI's
/// `openWindow` environment is only available inside a scene, so a view captures
/// it here once its window appears.
@MainActor
@Observable
final class WindowRouter {
    var openLibrary: (() -> Void)?
}
