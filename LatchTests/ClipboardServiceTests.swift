import Testing
@testable import Latch

struct ClipboardServiceTests {
    @Test("Reads valid clipboard text and round trips writes")
    func readAndWrite() throws {
        let clipboard = ClipboardDouble(text: "Copied")
        let service = ClipboardService(clipboard: clipboard)
        #expect(try service.readText() == "Copied")

        try service.writeText("Updated")
        #expect(clipboard.text == "Updated")
        #expect(clipboard.writes == ["Updated"])
    }

    @Test("Unavailable and whitespace-only clipboard text are distinguishable")
    func emptyClipboard() {
        #expect(throws: LatchError.clipboardEmpty) {
            try ClipboardService(clipboard: ClipboardDouble()).readText()
        }
        #expect(throws: LatchError.clipboardEmpty) {
            try ClipboardService(clipboard: ClipboardDouble(text: " \n")).readText()
        }
    }

    @Test("A failed clipboard write reports an error")
    func failedWrite() {
        let clipboard = ClipboardDouble(text: "Original")
        clipboard.writeSucceeds = false
        #expect(throws: LatchError.clipboardWriteFailed) {
            try ClipboardService(clipboard: clipboard).writeText("New")
        }
        #expect(clipboard.text == "Original")
    }
}
