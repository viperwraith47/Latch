import Foundation

enum ClipFiltering {
    static let maximumTitleLength = 80

    static func suggestedTitle(for text: String) -> String {
        let firstLine = text
            .split(whereSeparator: \.isNewline)
            .first?
            .trimmingCharacters(in: .whitespaces) ?? ""
        return String(firstLine.prefix(maximumTitleLength))
    }

    static func isBlank(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    static func matches(_ clip: SavedClip, query: String) -> Bool {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return true }

        return [clip.title, clip.text].contains { value in
            value.range(
                of: query,
                options: [.caseInsensitive, .diacriticInsensitive]
            ) != nil
        }
    }

    static func visibleClips(
        from clips: [SavedClip],
        query: String,
        pinnedOnly: Bool
    ) -> [SavedClip] {
        clips
            .filter { (!pinnedOnly || $0.isPinned) && matches($0, query: query) }
            .sorted(by: SavedClip.comesBefore)
    }
}
