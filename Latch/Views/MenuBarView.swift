import AppKit
import SwiftUI

struct MenuBarView: View {
    @Environment(ClipStore.self) private var store
    @Environment(AppRouting.self) private var routing
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @State private var query = ""
    @State private var errorMessage: AlertMessage?
    @State private var copiedID: UUID?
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
                if !query.isEmpty {
                    Button("Clear search", systemImage: "xmark.circle.fill") {
                        query = ""
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .labelStyle(.iconOnly)
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 10)

            Divider()

            Group {
                if clips.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(clips, id: \.id) { clip in
                                HStack(spacing: 4) {
                                    Button {
                                        copy(clip)
                                    } label: {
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
                                                .lineLimit(1)
                                                .truncationMode(.tail)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 7)
                                        .contentShape(.rect)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Copy \(clip.title)")
                                    .accessibilityValue(clip.text)
                                    .accessibilityHint("Copies this saved text to the clipboard.")
                                    .draggable(clip.text)

                                    Button(
                                        clip.isPinned ? "Unpin" : "Pin",
                                        systemImage: clip.isPinned ? "pin.slash" : "pin"
                                    ) {
                                        pin(clip)
                                    }
                                    .buttonStyle(.plain)
                                    .labelStyle(.iconOnly)
                                    .foregroundStyle(Color.secondary)
                                    .frame(width: 30, height: 30)
                                    .accessibilityLabel(clip.isPinned ? "Unpin \(clip.title)" : "Pin \(clip.title)")
                                }
                                .padding(.horizontal, 4)
                            }
                        }
                        .padding(4)
                    }
                    .frame(minHeight: 100, maxHeight: 340)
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
                    .accessibilityLabel("Dismiss error")
                }
                .padding(12)
                .accessibilityElement(children: .combine)
            }

            Divider()

            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 10) {
                    glassButton("New Text", systemImage: "square.and.pencil") {
                        openLibrary(newText: true)
                    }
                    glassButton("Open Latch", systemImage: "macwindow") {
                        openLibrary(newText: false)
                    }
                    Spacer()
                    if copiedID != nil {
                        Label("Copied", systemImage: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    glassButton("Settings", systemImage: "gearshape") {
                        openSettings()
                        NSApp.activate(ignoringOtherApps: true)
                    }
                }
            }
            .padding(10)
        }
        .frame(width: 380)
        .onAppear { focusedField = .menuBarSearch }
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

    private func glassButton(_ label: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(label, systemImage: systemImage, action: action)
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .frame(width: 32, height: 32)
            .glassEffect(reduceTransparency ? .identity : .regular, in: .circle)
            .help(label)
            .accessibilityLabel(label)
    }

    private func saveClipboard() {
        do {
            let clip = try store.saveClipboard()
            copiedID = nil
            errorMessage = nil
            openLibrary(newText: false)
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .selectClip, object: clip.id)
            }
        } catch {
            copiedID = nil
            errorMessage = error.alertMessage
        }
    }

    private func copy(_ clip: SavedClip) {
        do {
            try store.copyToClipboard(clip)
            copiedID = clip.id
            errorMessage = nil
        } catch {
            copiedID = nil
            errorMessage = error.alertMessage
        }
    }

    private func pin(_ clip: SavedClip) {
        do {
            try store.togglePin(clip)
            errorMessage = nil
        } catch {
            errorMessage = error.alertMessage
        }
    }

    private func openLibrary(newText: Bool) {
        if newText { routing.editor = ClipDraft() }
        openWindow(id: "library")
        NSApp.activate(ignoringOtherApps: true)
    }
}

extension Notification.Name {
    static let selectClip = Notification.Name("Latch.selectClip")
}
