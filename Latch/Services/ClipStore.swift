import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class ClipStore {
    let modelContainer: ModelContainer
    let modelContext: ModelContext
    private let clipboard: ClipboardService

    private(set) var clips: [SavedClip] = []

    init(
        modelContainer: ModelContainer? = nil,
        clipboard: ClipboardService = ClipboardService()
    ) throws {
        let configuration = ModelConfiguration(
            schema: Schema([SavedClip.self]),
            isStoredInMemoryOnly: false
        )
        self.modelContainer = try modelContainer ?? ModelContainer(
            for: SavedClip.self,
            configurations: configuration
        )
        self.modelContext = ModelContext(self.modelContainer)
        self.clipboard = clipboard
        try reload()
    }

    static func makeInMemory(clipboard: ClipboardService) throws -> ClipStore {
        let configuration = ModelConfiguration(
            schema: Schema([SavedClip.self]),
            isStoredInMemoryOnly: true
        )
        let container = try ModelContainer(
            for: SavedClip.self,
            configurations: configuration
        )
        return try ClipStore(modelContainer: container, clipboard: clipboard)
    }

    func reload() throws {
        do {
            clips = try modelContext.fetch(FetchDescriptor<SavedClip>())
                .sorted(by: SavedClip.comesBefore)
        } catch {
            throw LatchError.persistenceFailed(error.localizedDescription)
        }
    }

    @discardableResult
    func saveClipboard() throws -> SavedClip {
        try save(text: clipboard.readText())
    }

    @discardableResult
    func save(text: String, title: String? = nil, at date: Date = Date()) throws -> SavedClip {
        guard !ClipFiltering.isBlank(text) else { throw LatchError.blankClip }

        let suppliedTitle = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let resolvedTitle = suppliedTitle.isEmpty
            ? ClipFiltering.suggestedTitle(for: text)
            : suppliedTitle

        if let existing = clips.first(where: { $0.text == text }) {
            let previousTitle = existing.title
            let previousUpdatedAt = existing.updatedAt
            let previousLastUsedAt = existing.lastUsedAt
            if title != nil { existing.title = resolvedTitle }
            existing.updatedAt = date
            existing.lastUsedAt = date
            do {
                try commit()
            } catch {
                existing.title = previousTitle
                existing.updatedAt = previousUpdatedAt
                existing.lastUsedAt = previousLastUsedAt
                throw error
            }
            return existing
        }

        let clip = SavedClip(title: resolvedTitle, text: text, createdAt: date, updatedAt: date, lastUsedAt: date)
        modelContext.insert(clip)
        do {
            try commit()
        } catch {
            modelContext.delete(clip)
            try? modelContext.save()
            throw error
        }
        return clip
    }

    func update(_ clip: SavedClip, title: String, text: String, at date: Date = Date()) throws {
        guard !ClipFiltering.isBlank(text) else { throw LatchError.blankClip }

        let previousTitle = clip.title
        let previousText = clip.text
        let previousUpdatedAt = clip.updatedAt
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        clip.title = trimmedTitle.isEmpty ? ClipFiltering.suggestedTitle(for: text) : trimmedTitle
        clip.text = text
        clip.updatedAt = date

        do {
            try commit()
        } catch {
            clip.title = previousTitle
            clip.text = previousText
            clip.updatedAt = previousUpdatedAt
            throw error
        }
    }

    func togglePin(_ clip: SavedClip) throws {
        let previous = clip.isPinned
        clip.isPinned.toggle()
        do {
            try commit()
        } catch {
            clip.isPinned = previous
            throw error
        }
    }

    func delete(_ clip: SavedClip) throws {
        modelContext.delete(clip)
        do {
            try commit()
        } catch {
            modelContext.rollback()
            try reload()
            throw error
        }
    }

    func copyToClipboard(_ clip: SavedClip, at date: Date = Date()) throws {
        try clipboard.writeText(clip.text)
        let previousDate = clip.lastUsedAt
        clip.lastUsedAt = date
        do {
            try commit()
        } catch {
            clip.lastUsedAt = previousDate
            // The pasteboard already succeeded; don't report it as a failed copy.
        }
    }

    func clip(id: UUID?) -> SavedClip? {
        guard let id else { return nil }
        return clips.first { $0.id == id }
    }

    private func commit() throws {
        do {
            try modelContext.save()
            try reload()
        } catch {
            throw LatchError.persistenceFailed(error.localizedDescription)
        }
    }
}
