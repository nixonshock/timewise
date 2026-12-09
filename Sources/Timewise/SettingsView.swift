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
                        Toggle("Show Timewise in the menu bar", isOn: Binding(
                            get: { store.menuBarVisible },
                            set: { on in
                                store.menuBarVisible = on
                                if !on { AppDelegate.shared.showMainWindow(section: "settings") }
                            }
                        ))
                        .toggleStyle(.switch)
                        .font(.system(size: 12))

                        Group {
                            Toggle("Show the alarm or timer time", isOn: Binding(
                                get: { store.showTime },
                                set: { store.showTime = $0 }
                            ))
                            .toggleStyle(.switch)
                            .font(.system(size: 12))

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

                            Toggle("Show cities in the menu bar", isOn: Binding(
                                get: { store.showCitiesInMenuBar },
                                set: { store.showCitiesInMenuBar = $0 }
                            ))
                            .toggleStyle(.switch)
                            .font(.system(size: 12))

                            Toggle("Show a sun / moon next to each city", isOn: Binding(
                                get: { store.showDayNight },
                                set: { store.showDayNight = $0 }
                            ))
                            .toggleStyle(.switch)
                            .font(.system(size: 12))
                            .disabled(!store.showCitiesInMenuBar)
                            .opacity(store.showCitiesInMenuBar ? 1 : 0.5)

                            Toggle("Show the week number (W50)", isOn: Binding(
                                get: { store.showWeekNumber },
                                set: { store.showWeekNumber = $0 }
                            ))
                            .toggleStyle(.switch)
                            .font(.system(size: 12))

                            Toggle("Show how much of the day has gone (68%)", isOn: Binding(
                                get: { store.showDayProgress },
                                set: { store.showDayProgress = $0 }
                            ))
                            .toggleStyle(.switch)
                            .font(.system(size: 12))
                        }
                        .disabled(!store.menuBarVisible)
                        .opacity(store.menuBarVisible ? 1 : 0.5)

                        HStack(spacing: 6) {
                            Image(systemName: "clock")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                            Text(store.menuBarPreviewText().trimmingCharacters(in: .whitespaces).isEmpty
                                 ? "icon only"
                                 : store.menuBarPreviewText().trimmingCharacters(in: .whitespaces))
                                .font(.system(size: 11, weight: .medium).monospacedDigit())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .fill(Color.primary.opacity(0.07))
                                )
                            Spacer()
                        }

                        Text("Pick any mix. All three off leaves just the icon. Applies to the nearest alarm or timer; with nothing scheduled the time falls back to the current clock.")
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionLabel(text: "Desktop")
                        Toggle("Show a panel on the desktop", isOn: Binding(
                            get: { store.showDesktopPanel },
                            set: { store.showDesktopPanel = $0 }
                        ))
                        .toggleStyle(.switch)
                        .font(.system(size: 12))

                        Text("A small card pinned to the desktop — behind your windows, in front of the wallpaper — with the next alarm or timer and a live countdown. Drag it anywhere; the position is remembered. Use “Show Desktop” (or ⌥⌘H) to bring it forward.")
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)

                        if store.showDesktopPanel {
                            Button("Reset position") {
                                UserDefaults.standard.removeObject(forKey: "desktopPanelOrigin")
                                DesktopPanelController.shared.applyVisibility()
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11))
                            .foregroundColor(.accentColor)
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionLabel(text: "Alerts")
                        Toggle("Speak the alarm name when it fires", isOn: Binding(
                            get: { store.speakAlarmName },
                            set: { store.speakAlarmName = $0 }
                        ))
                        .toggleStyle(.switch)
                        .font(.system(size: 12))

                        Text("Alarms always chime and post a notification; this switch controls the spoken name. Voice speed is on the Talking clock screen.")
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)

                        Divider().opacity(0.4)

                        Toggle("Repeat every 60 seconds until dismissed", isOn: Binding(
                            get: { store.nagEnabled },
                            set: { store.nagEnabled = $0 }
                        ))
                        .toggleStyle(.switch)
                        .font(.system(size: 12))

                        HStack(spacing: 8) {
                            Text("Snooze length")
                                .font(.system(size: 12))
                            Picker("", selection: Binding(
                                get: { store.snoozeMinutes },
                                set: { store.snoozeMinutes = $0 }
                            )) {
                                Text("5 minutes").tag(5)
                                Text("9 minutes").tag(9)
                                Text("10 minutes").tag(10)
                                Text("15 minutes").tag(15)
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .controlSize(.small)
                            .frame(width: 110)
                            Spacer()
                        }

                        Text("Snooze parks a ringing alert for this long, then rings once more. Repeat only rings while an alert is still on screen — dismiss it and it stops.")
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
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
