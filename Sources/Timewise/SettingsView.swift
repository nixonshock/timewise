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
    @State private var tab = 1

    var body: some View {
        VStack(spacing: 0) {
            header
            Picker("", selection: $tab) {
                Text("Menu bar").tag(1)
                Text("Alerts").tag(2)
                Text("Desktop").tag(3)
                Text("General").tag(0)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 18)
            .padding(.bottom, 12)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    switch tab {
                    case 1: menuBarTab
                    case 2: alertsTab
                    case 3: desktopTab
                    default: generalTab
                    }
                }
                .padding(18)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Settings")
                .font(.system(size: 19, weight: .semibold))
            Text("One place per idea — what the menu bar carries, how alerts behave, what sits on the desktop.")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18)
        .padding(.top, 18)
        .padding(.bottom, 14)
    }

    // MARK: - Menu bar

    private var menuBarTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            Card {
                VStack(alignment: .leading, spacing: 10) {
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

                    Text("Turning this off leaves a Dock icon so the app is never lost. Everything below only applies while it is on.")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 11) {
                    SectionLabel(text: "Alarms and timers")
                    Toggle("Show the time", isOn: binding(\.showTime))
                        .toggleStyle(.switch)
                        .font(.system(size: 12))
                    Toggle("Show the name", isOn: binding(\.showName))
                        .toggleStyle(.switch)
                        .font(.system(size: 12))
                    Toggle("Show the countdown", isOn: binding(\.showCountdown))
                        .toggleStyle(.switch)
                        .font(.system(size: 12))

                    Text("Any mix. All three off leaves just the icon.")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                }
                .disabled(!store.menuBarVisible)
                .opacity(store.menuBarVisible ? 1 : 0.5)
            }

            Card {
                VStack(alignment: .leading, spacing: 11) {
                    SectionLabel(text: "World clock")
                    Toggle("Show cities", isOn: binding(\.showCitiesInMenuBar))
                        .toggleStyle(.switch)
                        .font(.system(size: 12))
                    Toggle("Show a sun / moon next to each city", isOn: binding(\.showDayNight))
                        .toggleStyle(.switch)
                        .font(.system(size: 12))
                        .disabled(!store.showCitiesInMenuBar)
                        .opacity(store.showCitiesInMenuBar ? 1 : 0.5)

                    Text("Starred cities only, in the same order as the World clock list. Drag a city there to reorder the menu bar.")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .disabled(!store.menuBarVisible)
                .opacity(store.menuBarVisible ? 1 : 0.5)
            }

            Card {
                VStack(alignment: .leading, spacing: 11) {
                    SectionLabel(text: "Countdowns, sessions and prayer")
                    HStack(spacing: 8) {
                        Image(systemName: "calendar.badge.clock")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                        Text("Countdowns show when you star one on their own screen.")
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                        Spacer()
                    }

                    Toggle("Show market session open / close", isOn: Binding(
                        get: { store.showSessionsInMenuBar },
                        set: { store.showSessionsInMenuBar = $0 }
                    ))
                    .toggleStyle(.switch)
                    .font(.system(size: 12))

                    Toggle("Show the next prayer", isOn: Binding(
                        get: { store.prayerInMenuBar },
                        set: { on in
                            store.prayerInMenuBar = on
                            if on { store.prayerEnabled = true }
                        }
                    ))
                    .toggleStyle(.switch)
                    .font(.system(size: 12))

                    Text("Countdowns are starred on their own screen. Sessions and prayer use the cities and markets you already added; enabling prayer here also turns its times on.")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .disabled(!store.menuBarVisible)
                .opacity(store.menuBarVisible ? 1 : 0.5)
            }

            Card {
                VStack(alignment: .leading, spacing: 11) {
                    SectionLabel(text: "Desk facts")
                    Toggle("Show the week number (W50)", isOn: binding(\.showWeekNumber))
                        .toggleStyle(.switch)
                        .font(.system(size: 12))
                    Toggle("Show how much of the day has gone (68%)", isOn: binding(\.showDayProgress))
                        .toggleStyle(.switch)
                        .font(.system(size: 12))
                }
                .disabled(!store.menuBarVisible)
                .opacity(store.menuBarVisible ? 1 : 0.5)
            }

            Card {
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(text: "Preview")
                    HStack(spacing: 6) {
                        Image(systemName: "clock")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                        Text(previewText)
                            .font(.system(size: 11, weight: .medium).monospacedDigit())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(Color.primary.opacity(0.07))
                            )
                        Spacer()
                    }
                    Text("Exactly what will sit next to the icon, glyphs included.")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    private var previewText: String {
        let text = store.menuBarPreviewText().trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? "icon only" : text
    }

    private func binding(_ keyPath: ReferenceWritableKeyPath<ClockStore, Bool>) -> Binding<Bool> {
        Binding(
            get: { store[keyPath: keyPath] },
            set: { store[keyPath: keyPath] = $0 }
        )
    }

    // MARK: - Alerts

    private var alertsTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            Card {
                VStack(alignment: .leading, spacing: 11) {
                    SectionLabel(text: "When something fires")
                    Toggle("Speak the alarm name", isOn: binding(\.speakAlarmName))
                        .toggleStyle(.switch)
                        .font(.system(size: 12))
                    Toggle("Repeat every 60 seconds until dismissed", isOn: binding(\.nagEnabled))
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

                    Text("Repeat rings only while an alert is still on screen, so dismissing it stops the noise. Prayer chimes ignore this setting by design.")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 11) {
                    SectionLabel(text: "Voice")
                    Picker("", selection: Binding(
                        get: { store.speechSpeed },
                        set: { store.speechSpeed = $0 }
                    )) {
                        Text("Slow").tag("slow")
                        Text("Normal").tag("normal")
                        Text("Fast").tag("fast")
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 210)

                    HStack(spacing: 10) {
                        Button("Say a sample") {
                            Speaker.shared.say("It is \(store.spoken(store.now)).")
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.accentColor)
                        Spacer()
                    }

                    Text("Used by the talking clock, alarm names and prayer chimes.")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 11) {
                    SectionLabel(text: "Notifications")
                    Text("Alarms chime and speak without notification permission; permission only adds a banner to Notification Center.")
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
        }
    }

    // MARK: - Desktop

    private var desktopTab: some View {
        Card {
            VStack(alignment: .leading, spacing: 11) {
                SectionLabel(text: "Desktop panel")
                Toggle("Show a panel on the desktop", isOn: Binding(
                    get: { store.showDesktopPanel },
                    set: { store.showDesktopPanel = $0 }
                ))
                .toggleStyle(.switch)
                .font(.system(size: 12))

                Text("A small card pinned behind your windows and in front of the wallpaper, showing the next alarm or timer with a live countdown. Drag it anywhere; the position is remembered. ⌥⌘H brings it forward with the desktop.")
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
    }

    // MARK: - General

    private var generalTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            Card {
                VStack(alignment: .leading, spacing: 11) {
                    SectionLabel(text: "Startup")
                    Toggle("Launch Timewise at login", isOn: Binding(
                        get: { state.loginOn },
                        set: { state.setLogin($0) }
                    ))
                    .toggleStyle(.switch)
                    .font(.system(size: 12))
                    Text("Points at the copy of the app you are running. Move it to /Applications first, or the path will not survive a restart.")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel(text: "Data")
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
                    Text("Alarms, timers, cities, countdowns and settings live as JSON in ~/Library/Application Support/Timewise. Deleting that folder resets the app without touching your Mac's clocks.")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var versionText: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0"
        return "\(version) (\(build))"
    }

    private func revealDataFile() {
        let fm = FileManager.default
        guard let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        let folder = base.appendingPathComponent("Timewise", isDirectory: true)
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: folder.path)
    }
}
