import Foundation
import SwiftData

@Model
final class SavedClip: Identifiable {
    @Attribute(.unique) var id: UUID
    var title: String
    var text: String
    var isPinned: Bool
    var createdAt: Date
    var updatedAt: Date
    var lastUsedAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        text: String,
        isPinned: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        lastUsedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.text = text
        self.isPinned = isPinned
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.lastUsedAt = lastUsedAt
    }
}

extension SavedClip {
    static func comesBefore(_ lhs: SavedClip, _ rhs: SavedClip) -> Bool {
        if lhs.isPinned != rhs.isPinned {
            return lhs.isPinned
        }
        if lhs.lastUsedAt != rhs.lastUsedAt {
            return lhs.lastUsedAt > rhs.lastUsedAt
        }
        if lhs.createdAt != rhs.createdAt {
            return lhs.createdAt > rhs.createdAt
        }
        return lhs.id.uuidString < rhs.id.uuidString
    }
}
