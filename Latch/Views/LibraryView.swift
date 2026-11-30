import SwiftUI

enum ClipFilter: String, CaseIterable, Identifiable {
    case all
    case pinned

    var id: String { rawValue }
    var title: String { self == .all ? "All Items" : "Pinned" }
    var symbol: String { self == .all ? "tray.full" : "pin" }
}

struct LibraryView: View {
    @Environment(ClipStore.self) private var store
    @Environment(AppRouting.self) private var routing
    @Environment(WindowRouter.self) private var windowRouter
    @Environment(\.openWindow) private var openWindow
    @AppStorage("library.filter") private var filterRawValue = ClipFilter.all.rawValue
    @AppStorage("library.selection") private var restoredSelection = ""

    @State private var selection: UUID?
    @State private var searchText = ""
    @State private var isSearching = false
    @State private var pendingDeletion: SavedClip?
    @State private var alert: AlertMessage?
    @State private var feedback = InterfaceStatus()

    private var filter: ClipFilter {
        ClipFilter(rawValue: filterRawValue) ?? .all
    }

    private var visibleClips: [SavedClip] {
        ClipFiltering.visibleClips(from: store.clips, query: searchText, pinnedOnly: filter == .pinned)
    }

    private var selectedClip: SavedClip? {
        store.clip(id: selection)
    }

    var body: some View {
        @Bindable var routing = routing

        NavigationSplitView {
            FilterSidebar(
                selectedFilter: Binding(
                    get: { filter },
                    set: { filterRawValue = $0.rawValue }
                ),
                allCount: store.clips.count,
                pinnedCount: store.clips.filter(\.isPinned).count
            )
        } content: {
            ClipCollection(
                clips: visibleClips,
                filter: filter,
                searchText: $searchText,
                isSearching: $isSearching,
                selection: $selection,
                hasClips: !store.clips.isEmpty,
                onNew: { routing.editor = ClipDraft() },
                onSaveClipboard: saveClipboard,
                onCopy: copy,
                onPin: togglePin,
                onDelete: { pendingDeletion = $0 }
            )
        } detail: {
            ClipSelectionDetail(
                clip: selectedClip,
                feedback: feedback.message(for: selection),
                onCopy: copy,
                onEdit: { routing.editor = ClipDraft(clip: $0) },
                onPin: togglePin,
                onDelete: { pendingDeletion = $0 }
            )
        }
        .navigationSplitViewStyle(.balanced)
        .tint(.accentColor)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .focusable()
        .focusedValue(\.libraryActions, actions)
        .sheet(item: $routing.editor) { draft in
            ClipEditorSheet(draft: draft) { savedClip in
                filterRawValue = ClipFilter.all.rawValue
                searchText = ""
                selection = savedClip.id
                feedback.show("Saved to Latch", selection: savedClip.id)
            }
            .environment(store)
        }
        .confirmationDialog(
            "Delete this saved text?",
            item: $pendingDeletion,
            titleVisibility: .visible
        ) { clip in
            Button("Delete “\(clip.title)”", role: .destructive) {
                perform({
                    try store.delete(clip)
                }, onSuccess: {
                    feedback.show("Deleted “\(clip.title)”")
                })
                pendingDeletion = nil
            }
            Button("Cancel", role: .cancel) { pendingDeletion = nil }
        } message: { _ in
            Text("This removes the saved item from Latch. It doesn’t change your current clipboard.")
        }
        .alert(item: $alert) { alert in
            Alert(
                title: Text(alert.title),
                message: Text(alert.message),
                dismissButton: .default(Text("OK"))
            )
        }
        .dropDestination(for: String.self) { droppedText, _ in
            guard let text = droppedText.first, !ClipFiltering.isBlank(text) else {
                alert = LatchError.blankClip.alertMessage
                return false
            }
            perform {
                let clip = try store.save(text: text)
                filterRawValue = ClipFilter.all.rawValue
                selection = clip.id
                feedback.show("Dropped text saved to Latch", selection: clip.id)
            }
            return true
        }
        .onAppear {
            restoreSelection()
            windowRouter.openLibrary = { openWindow(id: "library") }
        }
        .onReceive(NotificationCenter.default.publisher(for: .selectClip)) { notification in
            guard let id = notification.object as? UUID,
                  store.clip(id: id) != nil else { return }
            filterRawValue = ClipFilter.all.rawValue
            searchText = ""
            selection = id
        }
        .onChange(of: visibleClips.map(\.id)) { _, ids in
            if let selection, !ids.contains(selection) {
                self.selection = ids.first
            } else if selection == nil {
                selection = ids.first
            }
        }
        .onChange(of: selection) { _, selection in
            restoredSelection = selection?.uuidString ?? ""
            feedback.clear()
        }
        .onChange(of: alert?.id) { _, _ in
            guard let alert else { return }
            AccessibilityAnnouncer.announce("\(alert.title). \(alert.message)")
        }
    }

    private var actions: LibraryActions {
        LibraryActions(
            saveClipboard: saveClipboard,
            newText: { routing.editor = ClipDraft() },
            search: { isSearching = true },
            copySelection: { if let selectedClip { copy(selectedClip) } },
            togglePin: { if let selectedClip { togglePin(selectedClip) } },
            deleteSelection: { pendingDeletion = selectedClip },
            hasSelection: selectedClip != nil
        )
    }

    private func restoreSelection() {
        if let restored = UUID(uuidString: restoredSelection),
           visibleClips.contains(where: { $0.id == restored }) {
            selection = restored
        } else {
            selection = visibleClips.first?.id
        }
    }

    private func saveClipboard() {
        perform {
            let clip = try store.saveClipboard()
            filterRawValue = ClipFilter.all.rawValue
            searchText = ""
            selection = clip.id
            feedback.show("Saved clipboard text to Latch", selection: clip.id)
        }
    }

    private func copy(_ clip: SavedClip) {
        perform {
            try store.copyToClipboard(clip)
            feedback.show("Copied “\(clip.title)” to the clipboard", selection: clip.id)
        }
    }

    private func togglePin(_ clip: SavedClip) {
        perform {
            try store.togglePin(clip)
            feedback.show(clip.isPinned ? "Pinned to the top" : "Removed from pinned items", selection: clip.id)
        }
    }

    private func perform(_ action: () throws -> Void, onSuccess: (() -> Void)? = nil) {
        do {
            try action()
            onSuccess?()
        } catch {
            alert = error.alertMessage
        }
    }
}

private struct FilterSidebar: View {
    @Binding var selectedFilter: ClipFilter
    let allCount: Int
    let pinnedCount: Int

    var body: some View {
        List(ClipFilter.allCases, selection: $selectedFilter) { item in
            Label(item.title, systemImage: item.symbol)
                .badge(item == .all ? allCount : pinnedCount)
                .tag(item)
        }
        .listStyle(.sidebar)
        .navigationTitle("Latch")
        .navigationSplitViewColumnWidth(min: 170, ideal: 185, max: 220)
    }
}

private struct ClipCollection: View {
    let clips: [SavedClip]
    let filter: ClipFilter
    @Binding var searchText: String
    @Binding var isSearching: Bool
    @Binding var selection: UUID?
    let hasClips: Bool
    let onNew: () -> Void
    let onSaveClipboard: () -> Void
    let onCopy: (SavedClip) -> Void
    let onPin: (SavedClip) -> Void
    let onDelete: (SavedClip) -> Void

    var body: some View {
        Group {
            if clips.isEmpty {
                ClipCollectionEmptyView(
                    hasClips: hasClips,
                    isSearching: !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    pinnedOnly: filter == .pinned
                )
            } else {
                List(clips, id: \.id, selection: $selection) { clip in
                    ClipRow(clip: clip)
                        .tag(clip.id)
                        .draggable(clip.text)
                        .contextMenu {
                            Button("Copy Saved Text", systemImage: "doc.on.doc") { onCopy(clip) }
                            Button(clip.isPinned ? "Unpin" : "Pin", systemImage: clip.isPinned ? "pin.slash" : "pin") {
                                onPin(clip)
                            }
                            Divider()
                            Button("Delete Saved Text…", systemImage: "trash", role: .destructive) {
                                onDelete(clip)
                            }
                        }
                }
                .listStyle(.inset)
            }
        }
        .navigationTitle(filter.title)
        .navigationSubtitle("\(clips.count) \(clips.count == 1 ? "item" : "items")")
        .searchable(text: $searchText, isPresented: $isSearching, placement: .toolbar, prompt: "Search saved text")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("New Text", systemImage: "square.and.pencil", action: onNew)
                    .help("Write or paste new text (⇧⌘N)")

                Button("Save Clipboard", systemImage: "doc.on.clipboard", action: onSaveClipboard)
                    .buttonStyle(.glassProminent)
                    .help("Save plain text currently on the clipboard (⌘N)")
            }
        }
    }
}

private struct ClipSelectionDetail: View {
    let clip: SavedClip?
    let feedback: String?
    let onCopy: (SavedClip) -> Void
    let onEdit: (SavedClip) -> Void
    let onPin: (SavedClip) -> Void
    let onDelete: (SavedClip) -> Void

    var body: some View {
        if let clip {
            ClipDetailView(
                clip: clip,
                feedback: feedback,
                onCopy: { onCopy(clip) },
                onEdit: { onEdit(clip) },
                onPin: { onPin(clip) },
                onDelete: { onDelete(clip) }
            )
        } else {
            ContentUnavailableView(
                "Select saved text",
                systemImage: "text.cursor",
                description: Text("Choose an item to read, edit, or copy it. Selecting an item never changes your clipboard.")
            )
        }
    }
}

private struct ClipCollectionEmptyView: View {
    let hasClips: Bool
    let isSearching: Bool
    let pinnedOnly: Bool

    var body: some View {
        if isSearching {
            ContentUnavailableView(
                "No matching text",
                systemImage: "magnifyingglass",
                description: Text("Try a different search. Latch searches names and full saved text.")
            )
        } else if pinnedOnly {
            ContentUnavailableView(
                "Nothing pinned",
                systemImage: "pin",
                description: Text("Pin an item to keep it at the top and find it here.")
            )
        } else if hasClips {
            ContentUnavailableView("No items in this view", systemImage: "tray")
        } else {
            ContentUnavailableView(
                "Keep useful text close",
                systemImage: "doc.on.clipboard",
                description: Text("Copy text in another app, then choose Save Clipboard. You can also drop text here or choose New Text.")
            )
        }
    }
}

private struct ClipRow: View {
    let clip: SavedClip

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Text(clip.title)
                    .font(.headline)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if clip.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }

            Text(clip.text)
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .truncationMode(.tail)

            Text(clip.lastUsedAt, format: .relative(presentation: .named))
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(clip.isPinned ? "Pinned, \(clip.title)" : clip.title)
        .accessibilityValue(clip.text)
        .accessibilityHint("Opens the saved text. Copy, Pin, and Delete are available in the context menu.")
    }
}
