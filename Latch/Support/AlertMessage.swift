import Foundation

struct AlertMessage: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

enum LatchError: LocalizedError, Equatable {
    case blankClip
    case clipboardEmpty
    case clipboardWriteFailed
    case persistenceFailed(String)

    var errorDescription: String? {
        switch self {
        case .blankClip:
            "There’s no text to save"
        case .clipboardEmpty:
            "There’s no text on the clipboard"
        case .clipboardWriteFailed:
            "Latch couldn’t copy this item"
        case .persistenceFailed:
            "Latch couldn’t save your changes"
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .blankClip:
            "Enter some text, or copy text in another app and try again."
        case .clipboardEmpty:
            "Copy some plain text, then choose Save Clipboard again. Other clipboard formats are left untouched."
        case .clipboardWriteFailed:
            "Try copying again. Your saved item has not been changed."
        case .persistenceFailed(let detail):
            "Your previous saved items are still on this Mac. Try again.\n\n\(detail)"
        }
    }
}

extension Error {
    var alertMessage: AlertMessage {
        AlertMessage(
            title: localizedDescription,
            message: (self as? LocalizedError)?.recoverySuggestion
                ?? "Try again. If the problem continues, restart Latch."
        )
    }
}
