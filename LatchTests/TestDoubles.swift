import Foundation
@testable import Latch

final class ClipboardDouble: Clipboard {
    var text: String?
    var writeSucceeds = true
    var writes: [String] = []

    init(text: String? = nil) {
        self.text = text
    }

    func readText() -> String? { text }

    func writeText(_ text: String) -> Bool {
        guard writeSucceeds else { return false }
        self.text = text
        writes.append(text)
        return true
    }
}

extension ClipStore {
    static func testStore(clipboard: ClipboardDouble = ClipboardDouble()) throws -> ClipStore {
        try makeInMemory(clipboard: ClipboardService(clipboard: clipboard))
    }
}
