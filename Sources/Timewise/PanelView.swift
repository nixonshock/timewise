import AppKit
import SwiftUI

struct PanelView: View {
    @ObservedObject var store: ClockStore

    var body: some View {
        VStack(spacing: 0) {
            if let alert = store.flash, alert.until > store.now {
                alertBanner(alert)
            }
            if let missed = store.missed {
                missedBanner(missed)
            }
            header
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    nextCard
                    quickTimers
                    if !store.timers.isEmpty {
                        activeTimers
                    }
                    upcomingAlarms
                }
                .padding(14)
            }
            .frame(height: 296)
            Divider()
            footer
        }
        .frame(width: 340)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(nsColor: .windowBackgroundColor))
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(0.035))
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
    }

    // MARK: - Fired alert

    private func alertBanner(_ item: FlashItem) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "bell.badge.fill")
                .font(.system(size: 12))
                .foregroundColor(.orange)
            Text(item.title)
                .font(.system(size: 12.5, weight: .semibold))
                .lineLimit(1)
            Spacer()
            Button("Snooze \(store.snoozeMinutes)m") {
                store.snoozeCurrent()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11.5, weight: .medium))
            .foregroundColor(.secondary)
            Button("Dismiss") {
                store.dismissFlash()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundColor(.orange)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity)
        .background(Color.orange.opacity(0.16))
    }

    /// Shown once after the Mac wakes or the app restarts with alarms in the
    /// gap. One card, not a burst of sound for each one.
    private func missedBanner(_ summary: MissedSummary) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "moon.zzz.fill")
                .font(.system(size: 12))
                .foregroundColor(.secondary)
            VStack(alignment: .leading, spacing: 1) {
                Text("\(summary.count) alarm\(summary.count == 1 ? "" : "s") missed while asleep")
                    .font(.system(size: 11.5, weight: .medium))
                    .lineLimit(1)
                Text("latest · \(summary.latestTitle) at \(store.clockText(summary.latestDate))")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Button("Ring once") {
                store.ringMissedOnce()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11))
            .foregroundColor(.accentColor)
            Button("Skip") {
                store.skipMissed()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11))
            .foregroundColor(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(Color.secondary.opacity(0.12))
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 7) {
            Image(systemName: "clock.fill")
                .font(.system(size: 11))
                .foregroundColor(.accentColor)
            Text("Timewise")
                .font(.system(size: 12.5, weight: .semibold))
            Text(store.clockText(store.now))
                .font(.system(size: 11).monospacedDigit())
                .foregroundColor(.secondary)
            Spacer()
            IconButton(symbol: "gearshape", help: "Settings") {
                StatusBarController.shared.closePopover()
                AppDelegate.shared.showSettingsAction()
            }
            IconButton(symbol: "power", help: "Quit Timewise") {
                NSApp.terminate(nil)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }

    // MARK: - Next up

    private var nextCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 3) {
                SectionLabel(text: "Next up")
                if let next = store.nextUp() {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(store.clockText(next.date))
                            .font(.system(size: 26, weight: .semibold).monospacedDigit())
                        Text(store.countdownText(next.date))
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        Spacer()
                        if next.isTimer {
                            Image(systemName: "timer")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                    }
                    Text(next.title)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                    Text(next.subtitle)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                } else {
                    Text("Nothing scheduled")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                        .padding(.top, 2)
                }
            }
        }
    }

    // MARK: - Timers

    private var quickTimers: some View {
        VStack(alignment: .leading, spacing: 7) {
            SectionLabel(text: "Start a timer")
            HStack(spacing: 6) {
                ForEach([1, 5, 10, 25], id: \.self) { minutes in
                    PillButton(title: "\(minutes)m") {
                        store.startTimer(name: "\(minutes) min", minutes: Double(minutes))
                    }
                }
                PillButton(title: "Custom…") {
                    StatusBarController.shared.closePopover()
                    AppDelegate.shared.showMainWindow(section: "timers")
                }
                Spacer()
            }
        }
    }

    private var activeTimers: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel(text: "Running")
            VStack(spacing: 5) {
                ForEach(store.timers) { timer in
                    HStack(spacing: 8) {
                        Image(systemName: "timer")
                            .font(.system(size: 11))
                            .foregroundColor(.accentColor)
                        Text(timer.name)
                            .font(.system(size: 12))
                            .lineLimit(1)
                        Spacer()
                        Text(timer.remaining(at: store.now).clockCountdown)
                            .font(.system(size: 12, weight: .medium).monospacedDigit())
                            .foregroundColor(.secondary)
                        IconButton(symbol: timer.paused ? "play.fill" : "pause.fill", help: timer.paused ? "Resume" : "Pause") {
                            store.pauseTimer(timer.id)
                        }
                        IconButton(symbol: "xmark", help: "Cancel timer") {
                            store.cancelTimer(timer.id)
                        }
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.primary.opacity(0.045))
                    )
                }
            }
        }
    }

    // MARK: - Alarms

    private var upcoming: [NextUp] {
        var items: [NextUp] = []
        for group in store.groups where group.enabled {
            for alarm in group.alarms where alarm.enabled {
                guard let date = store.nextOccurrence(of: alarm, after: store.now.addingTimeInterval(-60), rule: store.rule(for: alarm, in: group), window: store.routineWindow(for: group)) else { continue }
                items.append(NextUp(date: date, title: alarm.name, subtitle: group.name, isTimer: false))
            }
        }
        for alarm in store.looseAlarms where alarm.enabled {
            guard let date = store.nextOccurrence(of: alarm, after: store.now.addingTimeInterval(-60)) else { continue }
            items.append(NextUp(date: date, title: alarm.name, subtitle: "Alarm", isTimer: false))
        }
        items.sort { $0.date < $1.date }
        return Array(items.prefix(5))
    }

    private var upcomingAlarms: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                SectionLabel(text: "Alarms")
                Spacer()
                Button("Edit") {
                    StatusBarController.shared.closePopover()
                    AppDelegate.shared.showMainWindow(section: "alarms")
                }
                .buttonStyle(.plain)
                .font(.system(size: 11))
                .foregroundColor(.accentColor)
            }
            if upcoming.isEmpty {
                Text("No alarms yet — create a group in the main window.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            } else {
                VStack(spacing: 4) {
                    ForEach(upcoming) { item in
                        HStack(spacing: 8) {
                            Text(store.clockText(item.date))
                                .font(.system(size: 12, weight: .medium).monospacedDigit())
                            Text(item.title)
                                .font(.system(size: 12))
                                .lineLimit(1)
                            Spacer()
                            Text(item.subtitle)
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: 8) {
            Button {
                StatusBarController.shared.closePopover()
                AppDelegate.shared.showMainWindow()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "macwindow")
                        .font(.system(size: 11))
                    Text("Open Timewise")
                        .font(.system(size: 12, weight: .medium))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.primary.opacity(0.06))
                )
            }
            .buttonStyle(.plain)

            if store.talkingInterval > 0 {
                Label("\(store.talkingInterval)m", systemImage: "speaker.wave.2.fill")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .labelStyle(.titleAndIcon)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }
}
