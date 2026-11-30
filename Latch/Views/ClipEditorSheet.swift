import SwiftUI

struct ClipEditorSheet: View {
    let draft: ClipDraft
    let onSave: (SavedClip) -> Void

    @Environment(ClipStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var text: String
    @State private var saveError: AlertMessage?
    @FocusState private var focusedField: Field?

    private enum Field {
        case name
        case text
    }

    init(draft: ClipDraft, onSave: @escaping (SavedClip) -> Void) {
        self.draft = draft
        self.onSave = onSave
        _title = State(initialValue: draft.title)
        _text = State(initialValue: draft.text)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 5) {
                Text(draft.isNew ? "New saved text" : "Edit saved text")
                    .font(.title2.weight(.semibold))
                Text("Text is stored only on this Mac. Choose Save when you’re ready.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Name")
                    .font(.headline)
                TextField("Optional — use the first line of text", text: $title)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel("Saved item name")
                    .focused($focusedField, equals: .name)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Text")
                    .font(.headline)
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $text)
                        .font(.body)
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(Color(nsColor: .textBackgroundColor), in: .rect(cornerRadius: 8))
                        .overlay {
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(.separator, lineWidth: 1)
                        }
                        .accessibilityLabel("Text to save")
                        .focused($focusedField, equals: .text)

                    if text.isEmpty {
                        Text("Paste or write text…")
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 16)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .frame(minHeight: 240)
            }

            HStack {
                Text("\(text.count) characters")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .buttonStyle(.glass)
                    .keyboardShortcut(.cancelAction)
                Button(draft.isNew ? "Save Text" : "Save Changes") { save() }
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut("s")
                    .disabled(ClipFiltering.isBlank(text))
            }
        }
        .padding(24)
        .frame(width: 540)
        .frame(minHeight: 450, maxHeight: 700)
        .onAppear { focusedField = draft.isNew ? .text : .name }
        .onChange(of: saveError?.id) { _, _ in
            guard let saveError else { return }
            AccessibilityAnnouncer.announce("\(saveError.title). \(saveError.message)")
        }
        .alert(item: $saveError) { error in
            Alert(
                title: Text(error.title),
                message: Text(error.message),
                dismissButton: .default(Text("Keep Editing"))
            )
        }
    }

    private func save() {
        do {
            let clip: SavedClip
            if draft.isNew {
                clip = try store.save(text: text, title: title)
            } else if let existing = store.clip(id: draft.id) {
                try store.update(existing, title: title, text: text)
                clip = existing
            } else {
                clip = try store.save(text: text, title: title)
            }
            onSave(clip)
            dismiss()
        } catch {
            saveError = error.alertMessage
        }
    }
}
