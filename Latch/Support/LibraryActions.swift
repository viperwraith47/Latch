import SwiftUI

struct LibraryActions {
    let saveClipboard: () -> Void
    let newText: () -> Void
    let search: () -> Void
    let copySelection: () -> Void
    let togglePin: () -> Void
    let deleteSelection: () -> Void
    var hasSelection: Bool = false
}

private struct LibraryActionsKey: FocusedValueKey {
    typealias Value = LibraryActions
}

extension FocusedValues {
    var libraryActions: LibraryActions? {
        get { self[LibraryActionsKey.self] }
        set { self[LibraryActionsKey.self] = newValue }
    }
}

struct ClipDraft: Identifiable {
    let id: UUID
    let title: String
    let text: String
    let isNew: Bool

    init(clip: SavedClip) {
        id = clip.id
        title = clip.title
        text = clip.text
        isNew = false
    }

    init() {
        id = UUID()
        title = ""
        text = ""
        isNew = true
    }
}

@MainActor
@Observable
final class AppRouting {
    var editor: ClipDraft?
}
