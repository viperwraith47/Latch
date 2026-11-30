import Foundation
import SwiftData
import Testing
@testable import Latch

@MainActor
struct ClipStoreTests {
    @Test("Save preserves text, generates a title, and persists in SwiftData")
    func createAndFetch() throws {
        let store = try ClipStore.testStore()
        let clip = try store.save(text: "  git status\nKeep indentation", title: "  Git status ")

        #expect(clip.title == "Git status")
        #expect(clip.text == "  git status\nKeep indentation")
        #expect(store.clips.count == 1)
        let persisted = try store.modelContext.fetch(FetchDescriptor<SavedClip>())
        #expect(persisted.map(\.id) == [clip.id])
    }

    @Test("Blank input and empty clipboard do not create items")
    func invalidInput() throws {
        let store = try ClipStore.testStore()
        #expect(throws: LatchError.blankClip) { try store.save(text: "\n \t") }
        #expect(throws: LatchError.clipboardEmpty) { try store.saveClipboard() }
        #expect(store.clips.isEmpty)
    }

    @Test("An identical clipboard save reuses its existing record")
    func deduplicate() throws {
        let clipboard = ClipboardDouble(text: "swift test")
        let store = try ClipStore.testStore(clipboard: clipboard)
        let original = try store.saveClipboard()
        let duplicate = try store.saveClipboard()

        #expect(duplicate.id == original.id)
        #expect(store.clips.count == 1)
        #expect(duplicate.lastUsedAt >= original.lastUsedAt)
    }

    @Test("Editing validates input and a blank name falls back to the first line")
    func editing() throws {
        let store = try ClipStore.testStore()
        let clip = try store.save(text: "Original")
        try store.update(clip, title: " ", text: "Updated command\nSecond line")
        #expect(clip.title == "Updated command")
        #expect(clip.text == "Updated command\nSecond line")
        #expect(throws: LatchError.blankClip) { try store.update(clip, title: "Name", text: " ") }
        #expect(clip.text == "Updated command\nSecond line")
    }

    @Test("Pin and delete survive a store reload")
    func pinAndDelete() throws {
        let store = try ClipStore.testStore()
        let first = try store.save(text: "First")
        let second = try store.save(text: "Second")
        try store.togglePin(first)
        #expect(store.clips.map(\.id) == [first.id, second.id])
        #expect(store.clip(id: first.id)?.isPinned == true)

        try store.delete(first)
        #expect(store.clip(id: first.id) == nil)
        try store.reload()
        #expect(store.clips.map(\.id) == [second.id])
    }

    @Test("Copying updates usage only after the clipboard write succeeds")
    func clipboardWriteFailureDoesNotChangeSavedItem() throws {
        let clipboard = ClipboardDouble()
        let store = try ClipStore.testStore(clipboard: clipboard)
        let clip = try store.save(text: "copy me")
        let originalUsage = clip.lastUsedAt

        try store.copyToClipboard(clip, at: originalUsage.addingTimeInterval(10))
        #expect(clipboard.writes == ["copy me"])
        #expect(clip.lastUsedAt == originalUsage.addingTimeInterval(10))

        clipboard.writeSucceeds = false
        #expect(throws: LatchError.clipboardWriteFailed) {
            try store.copyToClipboard(clip, at: originalUsage.addingTimeInterval(20))
        }
        #expect(clip.lastUsedAt == originalUsage.addingTimeInterval(10))
        #expect(clipboard.writes == ["copy me"])
    }

    @Test("An isolated store recovers saved data from its container")
    func reloadFromSameContainer() throws {
        let clipboard = ClipboardDouble()
        let store = try ClipStore.testStore(clipboard: clipboard)
        let clip = try store.save(text: "Persist me", title: "Persisted")
        let reloaded = try ClipStore(modelContainer: store.modelContainer, clipboard: ClipboardService(clipboard: clipboard))
        #expect(reloaded.clip(id: clip.id)?.text == "Persist me")
        #expect(reloaded.clip(id: clip.id)?.title == "Persisted")
    }
}
