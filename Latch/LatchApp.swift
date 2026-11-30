import AppKit
import SwiftUI

@main
struct LatchApp: App {
    @State private var store: ClipStore?
    @State private var startupError: AlertMessage?
    @State private var routing = AppRouting()
    @FocusedValue(\.libraryActions) private var libraryActions

    init() {
        do {
            _store = State(initialValue: try ClipStore())
        } catch {
            _store = State(initialValue: nil)
            _startupError = State(initialValue: error.alertMessage)
        }
    }

    var body: some Scene {
        WindowGroup(id: "library") {
            Group {
                if let store {
                    LibraryView()
                        .environment(store)
                        .environment(routing)
                } else {
                    StartupFailureView(message: startupError)
                }
            }
            .frame(minWidth: 800, idealWidth: 1_040, minHeight: 540, idealHeight: 700)
        }
        .defaultSize(width: 1_040, height: 700)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Save Clipboard", systemImage: "doc.on.clipboard") {
                    libraryActions?.saveClipboard()
                }
                .keyboardShortcut("n")
                .disabled(libraryActions == nil)

                Button("New Text…", systemImage: "square.and.pencil") {
                    libraryActions?.newText()
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                .disabled(libraryActions == nil)
            }

            CommandGroup(after: .textEditing) {
                Button("Search Saved Text", systemImage: "magnifyingglass") {
                    libraryActions?.search()
                }
                .keyboardShortcut("f")
                .disabled(libraryActions == nil)
            }

            CommandGroup(after: .pasteboard) {
                Button("Copy Saved Text", systemImage: "doc.on.doc") {
                    libraryActions?.copySelection()
                }
                .keyboardShortcut(.return)
                .disabled(libraryActions?.hasSelection != true)

                Button("Pin or Unpin", systemImage: "pin") {
                    libraryActions?.togglePin()
                }
                .keyboardShortcut("p")
                .disabled(libraryActions?.hasSelection != true)

                Button("Delete Saved Text…", systemImage: "trash", role: .destructive) {
                    libraryActions?.deleteSelection()
                }
                .keyboardShortcut(.delete, modifiers: [.command])
                .disabled(libraryActions?.hasSelection != true)
            }
        }

        MenuBarExtra {
            if let store {
                MenuBarView()
                    .environment(store)
                    .environment(routing)
            } else {
                StartupFailureView(message: startupError)
                    .frame(width: 340)
                    .padding()
            }
        } label: {
            Image(systemName: "paperclip")
                .accessibilityLabel("Latch clipboard shelf")
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
        }
    }
}

private struct StartupFailureView: View {
    let message: AlertMessage?

    var body: some View {
        ContentUnavailableView {
            Label(message?.title ?? "Latch couldn’t open its library", systemImage: "exclamationmark.triangle")
        } description: {
            Text(message?.message ?? "Restart Latch to try again. Your saved data has not been deleted.")
                .frame(maxWidth: 440)
        }
        .padding()
    }
}
