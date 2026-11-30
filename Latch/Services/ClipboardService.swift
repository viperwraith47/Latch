import AppKit
import Foundation

protocol ClipboardReading: AnyObject {
    func readText() -> String?
}

protocol ClipboardWriting: AnyObject {
    func writeText(_ text: String) -> Bool
}

typealias Clipboard = ClipboardReading & ClipboardWriting

final class SystemClipboard: Clipboard {
    private let pasteboard: NSPasteboard

    init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    func readText() -> String? {
        pasteboard.string(forType: .string)
    }

    func writeText(_ text: String) -> Bool {
        pasteboard.clearContents()
        return pasteboard.setString(text, forType: .string)
    }
}

struct ClipboardService {
    private let clipboard: any Clipboard

    init(clipboard: any Clipboard = SystemClipboard()) {
        self.clipboard = clipboard
    }

    func readText() throws -> String {
        guard let text = clipboard.readText(), !ClipFiltering.isBlank(text) else {
            throw LatchError.clipboardEmpty
        }
        return text
    }

    func writeText(_ text: String) throws {
        guard clipboard.writeText(text) else {
            throw LatchError.clipboardWriteFailed
        }
    }
}
