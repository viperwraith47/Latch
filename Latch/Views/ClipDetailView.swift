import SwiftUI

struct ClipDetailView: View {
    let clip: SavedClip
    let feedback: String?
    let onCopy: () -> Void
    let onEdit: () -> Void
    let onPin: () -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(clip.title)
                                .font(.largeTitle.weight(.semibold))
                                .tracking(-0.5)
                                .fixedSize(horizontal: false, vertical: true)
                            if clip.isPinned {
                                Label("Pinned", systemImage: "pin.fill")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .labelStyle(.titleAndIcon)
                            }
                        }

                        Text("Saved \(clip.createdAt.formatted(date: .abbreviated, time: .shortened)) · \(clip.text.count) characters")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }

                    Divider()

                    Text(clip.text)
                        .font(.body)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel("Saved text")
                }
                .frame(maxWidth: 720, alignment: .leading)
                .padding(32)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Color(nsColor: .textBackgroundColor))

            if let feedback {
                Divider()
                Label(feedback, systemImage: "checkmark.circle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(.bar)
                    .accessibilityLabel(feedback)
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
        .navigationTitle(clip.title)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button(clip.isPinned ? "Unpin" : "Pin", systemImage: clip.isPinned ? "pin.slash" : "pin") {
                    onPin()
                }
                .help(clip.isPinned ? "Unpin this item (⌘P)" : "Pin this item to the top (⌘P)")

                Button("Edit", systemImage: "pencil") {
                    onEdit()
                }
                .help("Rename or edit this saved text")

                Button("Delete", systemImage: "trash", role: .destructive) {
                    onDelete()
                }
                .help("Delete this saved item (⌘Delete)")

                Button("Copy", systemImage: "doc.on.doc") {
                    onCopy()
                }
                .buttonStyle(.glassProminent)
                .help("Copy saved text to the clipboard (⌘Return)")
                .accessibilityLabel("Copy saved text")
                .accessibilityHint("Replaces the text representation on your clipboard.")
            }
        }
        .draggable(clip.text)
    }
}
