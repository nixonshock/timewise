import AppKit
import SwiftUI

final class SettingsState: ObservableObject {
    @Published var loginOn = LoginItem.shared.isEnabled

    func setLogin(_ on: Bool) {
        LoginItem.shared.setEnabled(on)
        loginOn = LoginItem.shared.isEnabled
    }
}

struct SettingsView: View {
    @ObservedObject var store: ClockStore
    @StateObject private var state = SettingsState()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionLabel(text: "General")
                        Toggle("Launch Timewise at login", isOn: Binding(
                            get: { state.loginOn },
                            set: { state.setLogin($0) }
                        ))
                        .toggleStyle(.switch)
                        .font(.system(size: 12))
                        Text("Adds a login item pointing at the copy of the app you are running. Move the app to /Applications first, or the path will not survive a restart.")
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionLabel(text: "Menu bar")
                        Picker("Show in the menu bar", selection: Binding(
                            get: { store.menuBarMode },
                            set: { store.menuBarMode = $0 }
                        )) {
                            Text("Next alarm / timer").tag("next")
                            Text("Clock time").tag("time")
                            Text("Both").tag("both")
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()

                        if store.menuBarMode == "next" {
                            Toggle("Show the alarm or timer name", isOn: Binding(
                                get: { store.showName },
                                set: { store.showName = $0 }
                            ))
                            .toggleStyle(.switch)
                            .font(.system(size: 12))

                            Toggle("Show the countdown", isOn: Binding(
                                get: { store.showCountdown },
                                set: { store.showCountdown = $0 }
                            ))
                            .toggleStyle(.switch)
                            .font(.system(size: 12))
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionLabel(text: "Notifications")
                        Text("Alarms chime and speak even without notification permission. Permission only adds a banner to Notification Center.")
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 10) {
                            Button("Request permission") {
                                Notifier.shared.requestAuthorization()
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.accentColor)
                            Button("Open Notification settings") {
                                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.notifications") {
                                    NSWorkspace.shared.open(url)
                                }
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel(text: "About")
                        HStack {
                            Text("Timewise \(versionText)")
                                .font(.system(size: 12))
                            Spacer()
                            Button("Show data file") {
                                revealDataFile()
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        }
                        Text("Alarms, timers and settings are stored as JSON in ~/Library/Application Support/Timewise.")
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(18)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Settings")
                .font(.system(size: 19, weight: .semibold))
            Text("Menu bar behaviour, login item and notifications.")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
        }
    }

    private var versionText: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
        return version
    }

    private func revealDataFile() {
        let fm = FileManager.default
        guard let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        let url = base.appendingPathComponent("Timewise", isDirectory: true)
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}
