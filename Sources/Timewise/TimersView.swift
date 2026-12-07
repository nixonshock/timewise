import SwiftUI

struct TimersView: View {
    @ObservedObject var store: ClockStore
    @ObservedObject var ui: UIState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                composer
                if store.timers.isEmpty {
                    Card {
                        Text("No timers running.")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(text: "Running")
                        ForEach(store.timers) { timer in
                            TimerRow(store: store, timerID: timer.id)
                        }
                    }
                }
            }
            .padding(18)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Timers")
                .font(.system(size: 19, weight: .semibold))
            Text("Named countdowns. The menu bar always shows the nearest one.")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
        }
    }

    /// A preset inherits whatever name is typed in the field, then clears it.
    private func startPreset(_ minutes: Int) {
        let typed = ui.newTimerName.trimmingCharacters(in: .whitespacesAndNewlines)
        store.startTimer(name: typed.isEmpty ? "\(minutes) min" : typed, minutes: Double(minutes))
        ui.newTimerName = ""
    }

    private var composer: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(text: "New timer")
                HStack(spacing: 10) {
                    TextField("Name (optional)", text: Binding(
                        get: { ui.newTimerName },
                        set: { ui.newTimerName = $0 }
                    ))
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12))
                    .frame(width: 200)

                    Stepper(value: Binding(
                        get: { ui.newTimerMinutes },
                        set: { ui.newTimerMinutes = min(600, max(1, $0)) }
                    ), in: 1...600) {
                        Text("\(ui.newTimerMinutes) min")
                            .font(.system(size: 12).monospacedDigit())
                            .frame(width: 70, alignment: .leading)
                    }

                    Button {
                        store.startTimer(name: ui.newTimerName, minutes: Double(ui.newTimerMinutes))
                        ui.newTimerName = ""
                    } label: {
                        Text("Start")
                            .font(.system(size: 12, weight: .medium))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.accentColor))
                            .foregroundColor(.white)
                    }
                    .buttonStyle(.plain)

                    Spacer()
                }
                HStack(spacing: 6) {
                    ForEach([1, 3, 5, 10, 15, 25, 45, 60], id: \.self) { minutes in
                        PillButton(title: "\(minutes)m") {
                            startPreset(minutes)
                        }
                    }
                    Spacer()
                }
            }
        }
    }
}

struct TimerRow: View {
    @ObservedObject var store: ClockStore
    var timerID: UUID

    var body: some View {
        if let timer = store.timers.first(where: { $0.id == timerID }) {
            row(timer)
        }
    }

    private func row(_ timer: CountdownTimer) -> some View {
        let remaining = timer.remaining(at: store.now)
        let progress = timer.duration > 0 ? min(1, max(0, 1 - remaining / timer.duration)) : 0
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text(timer.name)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                ProgressView(value: progress)
                    .progressViewStyle(.linear)
                    .frame(width: 240)
            }
            Spacer()
            Text(remaining.clockCountdown)
                .font(.system(size: 20, weight: .medium).monospacedDigit())
                .foregroundColor(remaining < 60 ? .accentColor : .primary)
            Button(timer.paused ? "Resume" : "Pause") {
                store.pauseTimer(timerID)
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .medium))
            .foregroundColor(.accentColor)
            IconButton(symbol: "xmark", help: "Cancel timer") {
                store.cancelTimer(timerID)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }
}
