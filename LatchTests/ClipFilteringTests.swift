import Foundation
import Testing
@testable import Latch

struct ClipFilteringTests {
    @Test("Whitespace-only input is rejected without changing intentional newlines")
    func blankInput() {
        #expect(ClipFiltering.isBlank(" \t\r\n"))
        #expect(!ClipFiltering.isBlank("  command\n"))
    }

    @Test("Suggested title uses a trimmed first line and respects its boundary")
    func titles() {
        #expect(ClipFiltering.suggestedTitle(for: "  Build the release\nNotes") == "Build the release")
        #expect(ClipFiltering.suggestedTitle(for: String(repeating: "x", count: 100)).count == 80)
        #expect(ClipFiltering.suggestedTitle(for: "\n  Second line") == "Second line")
    }

    @Test("Search is case and diacritic insensitive across title and text")
    func search() {
        let clip = SavedClip(title: "Café deploy", text: "git push origin release")
        #expect(ClipFiltering.matches(clip, query: "CAFE"))
        #expect(ClipFiltering.matches(clip, query: "PUSH ORIGIN"))
        #expect(!ClipFiltering.matches(clip, query: "missing"))
        #expect(ClipFiltering.matches(clip, query: "  "))
    }

    @Test("Pinned items sort first and recent items sort within groups")
    func sortingAndPinnedFilter() {
        let date = Date(timeIntervalSince1970: 100)
        let older = SavedClip(title: "Older", text: "one", createdAt: date, lastUsedAt: date)
        let recent = SavedClip(title: "Recent", text: "two", createdAt: date, lastUsedAt: date.addingTimeInterval(10))
        let pinned = SavedClip(title: "Pinned", text: "three", isPinned: true, createdAt: date, lastUsedAt: date)

        #expect(ClipFiltering.visibleClips(from: [older, recent, pinned], query: "", pinnedOnly: false).map(\.id) == [pinned.id, recent.id, older.id])
        #expect(ClipFiltering.visibleClips(from: [older, recent, pinned], query: "", pinnedOnly: true).map(\.id) == [pinned.id])
    }
}
