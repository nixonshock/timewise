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
            Text("Each category decides for itself whether it appears in the menu bar.")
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
                VStack(alignment: .leading, spacing: 9) {
                    Toggle("Show Timewise in the menu bar", isOn: Binding(
                        get: { store.menuBarVisible },
                        set: { on in
                            store.menuBarVisible = on
                            if !on { AppDelegate.shared.showMainWindow(section: "settings") }
                        }
                    ))
                    .toggleStyle(.switch)
                    .font(.system(size: 12.5, weight: .medium))

                    Text("Off leaves a Dock icon so the app is never lost. The categories below only apply while this is on.")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Divider().opacity(0.35)

                    HStack(spacing: 10) {
                        Text("Text size")
                            .font(.system(size: 11.5))
                        Picker("", selection: Binding(
                            get: { store.menuBarFontSize },
                            set: { store.menuBarFontSize = $0 }
                        )) {
                            Text("Small").tag(10)
                            Text("Normal").tag(11)
                            Text("Large").tag(13)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 190)
                        Spacer()
                    }
                    .disabled(!store.menuBarVisible)
                    .opacity(store.menuBarVisible ? 1 : 0.5)

                    Text("Menu bar space is scarce — Small fits the most segments before macOS truncates them.")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .disabled(false)
            }

            categoryCard(
                title: "Alarms and timers",
                on: binding(\.showAlarmSegment),
                detail: "The nearest alarm or timer, and the clock when nothing is scheduled."
            ) {
                Toggle("Show the time", isOn: binding(\.showTime))
                Toggle("Show the name", isOn: binding(\.showName))
                Toggle("Show the countdown", isOn: binding(\.showCountdown))
            }

            categoryCard(
                title: "Countdowns",
                on: binding(\.showCountdownsInMenuBar),
                detail: "The nearest starred countdown, e.g. “SG trip in 15d”."
            ) {
                Text(starredCountdownText)
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
            }

            categoryCard(
                title: "Market sessions",
                on: binding(\.showSessionsInMenuBar),
                detail: "The next open or close among starred sessions, e.g. “NYSE opens in 12h”."
            ) {
                Toggle("Include the countdown", isOn: binding(\.showSessionCountdown))
                Text(starredSessionText)
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
            }

            categoryCard(
                title: "Prayer",
                on: Binding(
                    get: { store.prayerInMenuBar },
                    set: { on in
                        store.prayerInMenuBar = on
                        if on { store.prayerEnabled = true }
                    }
                ),
                detail: "The next prayer, e.g. “Maghrib in 1h 12m”. Turning this on also enables the times."
            ) {
                Toggle("Include the countdown", isOn: binding(\.showPrayerCountdown))
            }

            categoryCard(
                title: "World clock",
                on: binding(\.showCitiesInMenuBar),
                detail: "Starred cities only, in the order of the World clock list."
            ) {
                Toggle("Show a sun / moon next to each city", isOn: binding(\.showDayNight))
            }

            Card {
                VStack(alignment: .leading, spacing: 9) {
                    sectionTitle("Desk facts", on: nil)
                    Toggle("Show the week number (W50)", isOn: binding(\.showWeekNumber))
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .font(.system(size: 11.5))
                    Toggle("Show how much of the day has gone (68%)", isOn: binding(\.showDayProgress))
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .font(.system(size: 11.5))
                    Text("Always available — these are facts about now, not about your alarms.")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 8) {
                    sectionTitle("Preview", on: nil)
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

    /// One card per category: title, its own switch, then whatever that
    /// category can be tuned to.
    private func categoryCard<Content: View>(
        title: String,
        on: Binding<Bool>,
        detail: String,
        @ViewBuilder options: () -> Content
    ) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 9) {
                sectionTitle(title, on: on)
                Text(detail)
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 8) {
                    options()
                }
                .toggleStyle(.switch)
                .controlSize(.small)
                .font(.system(size: 11.5))
                .disabled(!on.wrappedValue)
                .opacity(on.wrappedValue ? 1 : 0.45)
                .padding(.top, 2)
            }
            .disabled(!store.menuBarVisible)
            .opacity(store.menuBarVisible ? 1 : 0.5)
        }
    }

    private func sectionTitle(_ title: String, on: Binding<Bool>?) -> some View {
        HStack(spacing: 8) {
            Text(title.uppercased())
                .font(.system(size: 9.5, weight: .semibold))
                .kerning(0.6)
                .foregroundColor(.secondary)
            Spacer()
            if let on {
                Toggle("", isOn: on)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .labelsHidden()
            }
        }
    }

    private var starredCountdownText: String {
        let starred = store.countdowns.filter { $0.inMenuBar }
        if starred.isEmpty { return "Star one on the Countdowns screen to choose which." }
        return "Showing: \(starred.map { $0.title }.joined(separator: ", "))"
    }

    private var starredSessionText: String {
        let starred = store.sessions.filter { $0.inMenuBar }
        if starred.isEmpty { return "Star a session on the Market sessions screen to choose which." }
        return "Showing: \(starred.map { $0.short }.joined(separator: ", "))"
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
                    sectionTitle("When something fires", on: nil)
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
                    sectionTitle("Voice", on: nil)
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

                    Button("Say a sample") {
                        Speaker.shared.say("It is \(store.spoken(store.now)).")
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.accentColor)

                    Text("Used by the talking clock, alarm names and prayer chimes.")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 11) {
                    sectionTitle("Notifications", on: nil)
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
                sectionTitle("Desktop panel", on: nil)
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
                    sectionTitle("Startup", on: nil)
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
                    sectionTitle("Data", on: nil)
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
