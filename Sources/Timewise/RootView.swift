import SwiftUI

struct RootView: View {
    @ObservedObject var store: ClockStore
    @ObservedObject var ui: UIState

    private struct Section: Identifiable {
        var id: String
        var title: String
        var symbol: String
    }

    private let sections: [Section] = [
        Section(id: "alarms", title: "Alarms", symbol: "alarm"),
        Section(id: "timers", title: "Timers", symbol: "timer"),
        Section(id: "world", title: "World clock", symbol: "globe"),
        Section(id: "countdowns", title: "Countdowns", symbol: "calendar.badge.clock"),
        Section(id: "markets", title: "Market sessions", symbol: "chart.line.uptrend.xyaxis"),
        Section(id: "prayer", title: "Prayer times", symbol: "moon.stars"),
        Section(id: "talking", title: "Talking clock", symbol: "speaker.wave.2"),
        Section(id: "settings", title: "Settings", symbol: "gearshape")
    ]

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 720, minHeight: 460)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 7) {
                Image(systemName: "clock.fill")
                    .font(.system(size: 13))
                    .foregroundColor(.accentColor)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Timewise")
                        .font(.system(size: 13, weight: .semibold))
                    Text(store.clockText(store.now))
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 14)
            .padding(.bottom, 12)

            ForEach(sections) { section in
                Button {
                    ui.section = section.id
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: section.symbol)
                            .font(.system(size: 11))
                            .frame(width: 16)
                        Text(section.title)
                            .font(.system(size: 12.5))
                        Spacer()
                        if let badge = badge(for: section.id), !badge.isEmpty {
                            Text(badge)
                                .font(.system(size: 10).monospacedDigit())
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(ui.section == section.id ? Color.accentColor.opacity(0.16) : Color.clear)
                    )
                    .foregroundColor(ui.section == section.id ? .accentColor : .primary)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 6)
            }

            Spacer()

            Text(versionText)
                .font(.system(size: 10))
                .foregroundColor(.secondary.opacity(0.7))
                .padding(10)
        }
        .frame(width: 186)
        .background(Color(nsColor: .underPageBackgroundColor))
    }

    private func badge(for id: String) -> String? {
        switch id {
        case "alarms":
            return "\(store.enabledAlarmCount)"
        case "timers":
            return store.timers.isEmpty ? nil : "\(store.timers.count)"
        case "talking":
            return store.talkingInterval > 0 ? "\(store.talkingInterval)m" : nil
        case "world":
            let pinned = store.worldCities.filter { $0.inMenuBar }.count
            return pinned == 0 ? nil : "\(pinned)"
        case "countdowns":
            return store.countdowns.isEmpty ? nil : "\(store.countdowns.count)"
        case "markets":
            return store.sessions.isEmpty ? nil : "\(store.sessions.count)"
        case "prayer":
            return store.prayerEnabled ? store.prayerMethodValue.title.components(separatedBy: " ").first : nil
        default:
            return nil
        }
    }

    private var versionText: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
        return "Version \(version)"
    }

    @ViewBuilder private var detail: some View {
        switch ui.section {
        case "timers":
            TimersView(store: store, ui: ui)
        case "world":
            WorldView(store: store)
        case "countdowns":
            CountdownsView(store: store)
        case "markets":
            SessionsView(store: store)
        case "prayer":
            PrayerView(store: store)
        case "talking":
            TalkingView(store: store)
        case "settings":
            SettingsView(store: store)
        default:
            AlarmsView(store: store)
        }
    }
}
