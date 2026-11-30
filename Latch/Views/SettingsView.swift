import AppKit
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @State private var launchAtLogin: Bool?
    @State private var isUpdating = false
    @State private var alert: AlertMessage?

    private let service = LaunchAtLogin()

    var body: some View {
        Form {
            Section("Startup") {
                Toggle("Launch Latch at login", isOn: Binding(
                    get: { launchAtLogin ?? false },
                    set: updateLaunchAtLogin
                ))
                .disabled(launchAtLogin == nil || isUpdating)

                Text("The Latch menu-bar item stays available after login. macOS may ask you to approve it in Login Items & Extensions.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button("Open Login Items Settings", systemImage: "gearshape") {
                    SMAppService.openSystemSettingsLoginItems()
                }
                .buttonStyle(.glass)
                .frame(minHeight: 28)
            }

            Section("Clipboard & Privacy") {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Clipboard capture")
                    Text("Only when you choose Save Clipboard")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
                LabeledContent("Supported content") {
                    Text("Plain text")
                        .foregroundStyle(.secondary)
                }
                LabeledContent("Storage") {
                    Text("On this Mac")
                        .foregroundStyle(.secondary)
                }

                Text("Latch does not monitor your clipboard, send text off your Mac, or require an account. Saving or copying text is always an explicit action. Copying a saved item replaces the clipboard’s text representation; Latch does not preserve other clipboard formats when it writes.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("About") {
                LabeledContent("Latch") {
                    Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 480, idealWidth: 540, maxWidth: 640)
        .fixedSize(horizontal: false, vertical: true)
        .navigationTitle("Settings")
        .task { refreshStatus() }
        .onChange(of: alert?.id) { _, _ in
            guard let alert else { return }
            AccessibilityAnnouncer.announce("\(alert.title). \(alert.message)")
        }
        .alert(item: $alert) { alert in
            Alert(
                title: Text(alert.title),
                message: Text(alert.message),
                dismissButton: .default(Text("OK"))
            )
        }
    }

    private func updateLaunchAtLogin(_ enabled: Bool) {
        guard !isUpdating else { return }
        isUpdating = true
        defer { isUpdating = false }
        do {
            try service.setEnabled(enabled)
            launchAtLogin = try service.isEnabled
        } catch {
            alert = error.alertMessage
            launchAtLogin = try? service.isEnabled
        }
    }

    private func refreshStatus() {
        do {
            launchAtLogin = try service.isEnabled
        } catch {
            alert = error.alertMessage
        }
    }
}
