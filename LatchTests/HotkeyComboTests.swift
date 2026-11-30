import AppKit
import Testing
@testable import Latch

@Suite("HotkeyComb")
struct HotkeyComboTests {
    @Test("Default shortcut is Command+Shift+Space")
    func defaultCombo() {
        let combo = HotkeyCombo.defaultCombo
        #expect(combo.keyCode == 49)
        #expect(combo.carbonModifiers == 0x0300)
        #expect(combo.display == "⇧⌘ Space")
    }

    @Test("The empty combo is empty")
    func emptyCombo() {
        #expect(HotkeyCombo.empty.isEmpty)
        #expect(!HotkeyCombo.defaultCombo.isEmpty)
    }

    @Test("Modifier symbols follow Control, Option, Shift, Command order")
    func symbols() {
        let flags: NSEvent.ModifierFlags = [.control, .option, .shift, .command]
        #expect(HotkeyCombo.symbols(for: flags) == "⌃⌥⇧⌘")
        #expect(HotkeyCombo.symbols(for: [.command, .shift]) == "⇧⌘")
        #expect(HotkeyCombo.symbols(for: [.command]) == "⌘")
        #expect(HotkeyCombo.symbols(for: []) == "")
    }

    @Test("Carbon modifier flags round-trip from NSEvent flags")
    func carbonFlags() {
        #expect(HotkeyCombo.carbonFlags(for: [.command, .shift]) == 0x0300)
        #expect(HotkeyCombo.carbonFlags(for: [.control, .option]) == 0x1800)
        #expect(HotkeyCombo.carbonFlags(for: []) == 0)
    }

    @Test("Key labels cover space, arrows, function keys, and letters")
    func labels() {
        #expect(HotkeyCombo.label(forKeyCode: 49, charactersIgnoringModifiers: " ") == "Space")
        #expect(HotkeyCombo.label(forKeyCode: 123, charactersIgnoringModifiers: nil) == "Left Arrow")
        #expect(HotkeyCombo.label(forKeyCode: 122, charactersIgnoringModifiers: nil) == "F1")
        #expect(HotkeyCombo.label(forKeyCode: 90, charactersIgnoringModifiers: nil) == "F20")
        #expect(HotkeyCombo.label(forKeyCode: 0, charactersIgnoringModifiers: "a") == "A")
        #expect(HotkeyCombo.label(forKeyCode: 999, charactersIgnoringModifiers: nil) == "Key 999")
    }
}
