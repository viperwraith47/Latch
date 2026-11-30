import AppKit
import SwiftUI

struct MenuBarView: View {
    @Environment(ClipStore.self) private var store
    @Environment(AppRouting.self) private var routing
    @Environment(WindowRouter.self) private var windowRouter
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var query = ""
    @State private var errorMessage: AlertMessage?
    @State private var copiedID: UUID?
    @State private var feedback = InterfaceStatus()
    @State private var focusedResultID: UUID?
    @FocusState private var focusedField: AppFocus?

    private var clips: [SavedClip] {
        ClipFiltering.visibleClips(from: store.clips, query: query, pinnedOnly: false)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Label("Latch", systemImage: "paperclip")
                    .font(.headline)
                Spacer()
                Button("Save Clipboard", systemImage: "plus") {
                    saveClipboard()
                }
                .buttonStyle(.glassProminent)
                .labelStyle(.iconOnly)
                .help("Save plain text currently on the clipboard")
                .accessibilityLabel("Save clipboard text")
                .accessibilityIdentifier("menubar.saveClipboard")
            }
            .padding(12)

            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                TextField("Search saved text", text: $query)
                    .textFieldStyle(.plain)
                    .focused($focusedField, equals: .menuBarSearch)
                    .accessibilityLabel("Search saved text")
                    .accessibilityHint(clips.isEmpty ? "No matching saved text." : "Press Down Arrow to browse results.")
                    .accessibilityIdentifier("menubar.search")
                    .onKeyPress(.downArrow) {
                        focusResult(at: 0)
                        return .handled
                    }
                    .onKeyPress(.upArrow) {
                        focusResult(at: clips.count - 1)
                        return .handled
                    }
                    .onKeyPress(.escape) {
                        guard !query.isEmpty else { return .ignored }
                        query = ""
                        return .handled
                    }
                if !query.isEmpty {
                    Button("Clear search", systemImage: "xmark.circle.fill") {
                        query = ""
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .labelStyle(.iconOnly)
                    .frame(width: 28, height: 28)
                    .help("Clear search")
                    .accessibilityIdentifier("menubar.clearSearch")
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 10)

            Divider()

            Group {
                if clips.isEmpty {
                    emptyState
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 2) {
                                ForEach(clips) { clip in
                                    ShelfResultRow(
                                        clip: clip,
                                        isFocused: focusedResultID == clip.id,
                                        isCopied: copiedID == clip.id,
                                        onCopy: { copy(clip) },
                                        onPin: { pin(clip) },
                                        move: { offset in moveResult(from: clip.id, offset: offset) },
                                        returnToSearch: {
                                            focusedResultID = nil
                                            focusedField = .menuBarSearch
                                        }
                                    )
                                    .focused($focusedField, equals: .menuBarResult(clip.id))
                                    .id(clip.id)
                                }
                            }
                            .padding(4)
                        }
                        .frame(minHeight: 100, maxHeight: 340)
                        .onChange(of: focusedResultID) { _, id in
                            guard let id else { return }
                            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) {
                                proxy.scrollTo(id, anchor: .center)
                            }
                        }
                    }
                }
            }
            .frame(minHeight: 140)

            if let errorMessage {
                Divider()
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(errorMessage.title)
                            .font(.callout.weight(.medium))
                        Text(errorMessage.message)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    Button("Dismiss", systemImage: "xmark") {
                        self.errorMessage = nil
                    }
                    .buttonStyle(.plain)
                    .labelStyle(.iconOnly)
                    .frame(width: 28, height: 28)
                    .help("Dismiss error")
                    .accessibilityLabel("Dismiss error")
                    .accessibilityIdentifier("menubar.dismissError")
                }
                .padding(12)
                .accessibilityElement(children: .combine)
            }

            Divider()

            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 10) {
                    glassButton("New Text", systemImage: "square.and.pencil", identifier: "menubar.newText") {
                        openLibrary(newText: true)
                    }
                    glassButton("Open Latch", systemImage: "macwindow", identifier: "menubar.openLibrary") {
                        openLibrary(newText: false)
                    }
                    Spacer()
                    if let status = feedback.message {
                        Label(status, systemImage: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .layoutPriority(-1)
                    }
                    glassButton("Settings", systemImage: "gearshape", identifier: "menubar.settings") {
                        openSettings()
                        NSApp.activate(ignoringOtherApps: true)
                    }
                }
            }
            .padding(10)
        }
        .frame(width: 380)
        .onAppear {
            focusedField = .menuBarSearch
            windowRouter.openLibrary = { openWindow(id: "library") }
        }
        .onChange(of: clips.map(\.id)) { _, ids in
            guard let focusedResultID, !ids.contains(focusedResultID) else { return }
            self.focusedResultID = nil
            if case .menuBarResult = focusedField {
                focusedField = .menuBarSearch
            }
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: query.isEmpty ? "doc.on.clipboard" : "magnifyingglass")
                .font(.title2)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(query.isEmpty ? (store.clips.isEmpty ? "No saved text" : "No matching items") : "No matching text")
                .font(.headline)
            Text(query.isEmpty && store.clips.isEmpty
                 ? "Copy text, then choose Save Clipboard. Nothing is recorded automatically."
                 : "Try a different search.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
    }

    private func glassButton(
        _ label: String,
        systemImage: String,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(label, systemImage: systemImage, action: action)
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .frame(width: 32, height: 32)
            .glassEffect(reduceTransparency ? .identity : .regular, in: .circle)
            .help(label)
            .accessibilityLabel(label)
            .accessibilityIdentifier(identifier)
    }

    private func focusResult(at index: Int) {
        guard clips.indices.contains(index) else { return }
        let id = clips[index].id
        focusedResultID = id
        focusedField = .menuBarResult(id)
    }

    private func moveResult(from id: UUID, offset: Int) {
        guard let index = clips.firstIndex(where: { $0.id == id }) else { return }
        let nextIndex = index + offset
        if clips.indices.contains(nextIndex) {
            focusResult(at: nextIndex)
        } else if offset < 0 {
            focusedResultID = nil
            focusedField = .menuBarSearch
        }
    }

    private func saveClipboard() {
        do {
            let clip = try store.saveClipboard()
            feedback.clear()
            copiedID = nil
            errorMessage = nil
            openLibrary(newText: false)
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .selectClip, object: clip.id)
            }
        } catch {
            copiedID = nil
            present(error)
        }
    }

    private func copy(_ clip: SavedClip) {
        do {
            try store.copyToClipboard(clip)
            copiedID = clip.id
            errorMessage = nil
            feedback.show("Copied")
        } catch {
            copiedID = nil
            present(error)
        }
    }

    private func pin(_ clip: SavedClip) {
        do {
            try store.togglePin(clip)
            copiedID = nil
            errorMessage = nil
            feedback.show(clip.isPinned ? "Pinned" : "Unpinned")
        } catch {
            present(error)
        }
    }

    private func present(_ error: Error) {
        let message = error.alertMessage
        errorMessage = message
        AccessibilityAnnouncer.announce("\(message.title). \(message.message)")
    }

    private func openLibrary(newText: Bool) {
        if newText { routing.editor = ClipDraft() }
        openWindow(id: "library")
        NSApp.activate(ignoringOtherApps: true)
    }
}

private struct ShelfResultRow: View {
    let clip: SavedClip
    let isFocused: Bool
    let isCopied: Bool
    let onCopy: () -> Void
    let onPin: () -> Void
    let move: (Int) -> Void
    let returnToSearch: () -> Void

    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 4) {
            Button(action: onCopy) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 4) {
                        Text(clip.title)
                            .font(.callout.weight(.medium))
                            .lineLimit(1)
                        if clip.isPinned {
                            Image(systemName: "pin.fill")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                        }
                    }
                    Text(clip.text)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .padding(.vertical, 7)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Copy \(clip.title)")
            .accessibilityValue("\(clip.isPinned ? "Pinned. " : "")\(clip.text)")
            .accessibilityHint("Copies this saved text to the clipboard.")
            .accessibilityAddTraits(isFocused ? .isSelected : [])
            .accessibilityIdentifier("menubar.result.\(clip.id.uuidString)")
            .draggable(clip.text)

            Button(
                clip.isPinned ? "Unpin" : "Pin",
                systemImage: clip.isPinned ? "pin.slash" : "pin"
            ) {
                onPin()
            }
            .buttonStyle(.plain)
            .labelStyle(.iconOnly)
            .foregroundStyle(isFocused || isHovered ? Color.primary : Color.secondary)
            .frame(width: 30, height: 30)
            .contentShape(.rect)
            .background(isHovered ? Color(nsColor: .unemphasizedSelectedContentBackgroundColor) : .clear, in: .circle)
            .help(clip.isPinned ? "Unpin" : "Pin")
            .accessibilityLabel(clip.isPinned ? "Unpin \(clip.title)" : "Pin \(clip.title)")
            .accessibilityIdentifier("menubar.pin.\(clip.id.uuidString)")
        }
        .padding(.horizontal, 4)
        .background {
            RoundedRectangle(cornerRadius: 7)
                .fill(rowBackground)
                .overlay {
                    if isFocused {
                        RoundedRectangle(cornerRadius: 7)
                            .strokeBorder(.selection.opacity(0.35), lineWidth: 1)
                    }
                }
        }
        .contentShape(.rect)
        .onHover { hovering in
            isHovered = hovering
        }
        .onKeyPress(.downArrow) {
            move(1)
            return .handled
        }
        .onKeyPress(.upArrow) {
            move(-1)
            return .handled
        }
        .onKeyPress(.return) {
            onCopy()
            return .handled
        }
        .onKeyPress(.escape) {
            returnToSearch()
            return .handled
        }
        .onKeyPress(phases: .down) { press in
            guard press.characters == "f", press.modifiers == .command else { return .ignored }
            returnToSearch()
            return .handled
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: isHovered)
    }

    private var rowBackground: Color {
        if isFocused { return Color(nsColor: .unemphasizedSelectedContentBackgroundColor) }
        if isHovered { return Color.primary.opacity(0.045) }
        return isCopied ? Color.accentColor.opacity(0.07) : .clear
    }
}

extension Notification.Name {
    static let selectClip = Notification.Name("Latch.selectClip")
}
