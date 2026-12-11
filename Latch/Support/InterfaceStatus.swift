import AppKit
import SwiftUI

@MainActor
@Observable
final class InterfaceStatus {
    private(set) var message: String?
    private var selectionID: UUID?
    private var clearTask: Task<Void, Never>?

    func show(_ message: String, selection: UUID? = nil, announcement: String? = nil) {
        clearTask?.cancel()
        self.message = message
        selectionID = selection
        AccessibilityAnnouncer.announce(announcement ?? message)
        clearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            self?.message = nil
        }
    }

    func message(for selection: UUID?) -> String? {
        selectionID == selection ? message : nil
    }

    func clear() {
        clearTask?.cancel()
        clearTask = nil
        message = nil
        selectionID = nil
    }
}

enum AccessibilityAnnouncer {
    @MainActor
    static func announce(_ message: String) {
        guard NSWorkspace.shared.isVoiceOverEnabled else { return }
        NSAccessibility.post(
            element: NSApp as Any,
            notification: .announcementRequested,
            userInfo: [
                .announcement: message,
                .priority: NSAccessibilityPriorityLevel.high.rawValue
            ]
        )
    }
}
