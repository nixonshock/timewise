import SwiftUI

struct TimersView: View {
    @ObservedObject var store: ClockStore
    @ObservedObject var ui: UIState
    @State private var durationText = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                composer
                    .onAppear {
                        if durationText.isEmpty { durationText = "\(ui.newTimerMinutes)m" }
                    }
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
                if !store.timerHistory.isEmpty {
                    recentSection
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

    private func startTyped() {
        guard let minutes = parseMinutes(durationText) else { return }
        let clamped = min(600, max(1, minutes))
        store.startTimer(name: ui.newTimerName, minutes: Double(clamped))
        ui.newTimerName = ""
        ui.newTimerMinutes = clamped
    }

    /// "8" → 8m · "8m" → 8m · "1h" → 60m · "1h30" / "1:30" → 90m ·
    /// "1.5h" → 90m · "90s" → 2m. A bare number is always minutes.
    private func parseMinutes(_ raw: String) -> Int? {
        let text = raw.lowercased().replacingOccurrences(of: " ", with: "")
        guard !text.isEmpty else { return nil }

        if let colon = text.firstIndex(of: ":") {
            let hours = Int(text[..<colon]) ?? 0
            let mins = Int(text[text.index(after: colon)...]) ?? 0
            let total = hours * 60 + mins
            return total > 0 ? total : nil
        }

        var total = 0.0
        var number = ""
        for ch in text {
            if ch.isNumber || ch == "." {
                number.append(ch)
            } else {
                guard let value = Double(number) else { return nil }
                number = ""
                switch ch {
                case "h": total += value * 60
                case "m": total += value
                case "s": total += value / 60
                default: return nil
                }
            }
        }
        if !number.isEmpty {
            guard let value = Double(number) else { return nil }
            total += value
        }
        let minutes = Int(total.rounded())
        return minutes > 0 ? minutes : nil
    }

    private func typedSummary(_ minutes: Int) -> String {
        if minutes < 60 { return "= \(minutes) min" }
        let hours = minutes / 60
        let rest = minutes % 60
        return rest == 0 ? "= \(hours)h" : "= \(hours)h \(rest)m"
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                SectionLabel(text: "Recent · last \(store.timerHistory.count)")
                Spacer()
                Button("Clear") { store.clearHistory() }
                    .buttonStyle(.plain)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            VStack(spacing: 4) {
                ForEach(store.timerHistory) { item in
                    Button {
                        store.restartHistory(item)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.accentColor)
                            Text(item.name)
                                .font(.system(size: 12.5))
                                .lineLimit(1)
                            Spacer()
                            Text(durationText(item.minutes))
                                .font(.system(size: 11).monospacedDigit())
                                .foregroundColor(.secondary)
                            Text(agoText(item.startedAt))
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                                .frame(width: 64, alignment: .trailing)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color.primary.opacity(0.045))
                        )
                    }
                    .buttonStyle(.plain)
                    .help("Start “\(item.name)” again")
                }
            }
        }
    }

    private func durationText(_ minutes: Double) -> String {
        let total = Int(minutes.rounded())
        if total < 60 { return "\(total) min" }
        let hours = total / 60
        let rem = total % 60
        return rem == 0 ? "\(hours)h" : "\(hours)h \(rem)m"
    }

    private func agoText(_ date: Date) -> String {
        let seconds = Int(max(0, Date().timeIntervalSince(date)))
        if seconds < 60 { return "just now" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes)m ago" }
        let hours = minutes / 60
        if hours < 24 { return "\(hours)h ago" }
        return "\(hours / 24)d ago"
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

                    TextField("8m", text: $durationText)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12).monospacedDigit())
                        .frame(width: 78)
                        .onSubmit { startTyped() }
                        .onChange(of: durationText) { newValue in
                            if let minutes = parseMinutes(newValue) {
                                ui.newTimerMinutes = min(600, max(1, minutes))
                            }
                        }

                    Button {
                        startTyped()
                    } label: {
                        Text("Start")
                            .font(.system(size: 12, weight: .medium))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.accentColor))
                            .foregroundColor(.white)
                    }
                    .buttonStyle(.plain)
                    .disabled(parseMinutes(durationText) == nil)
                    .opacity(parseMinutes(durationText) == nil ? 0.45 : 1)

                    if let minutes = parseMinutes(durationText) {
                        Text(typedSummary(minutes))
                            .font(.system(size: 10.5).monospacedDigit())
                            .foregroundColor(.secondary)
                    }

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
        let urgent = remaining <= 60
        let tint: Color = timer.paused ? Color.secondary : (urgent ? Color.orange : Color.accentColor)
        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 7) {
                Text(timer.name)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.tail)
                ProgressFill(progress: progress, tint: tint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(remaining.clockCountdown)
                .font(.system(size: 19, weight: .medium).monospacedDigit())
                .foregroundColor(urgent ? .orange : .primary)
                .frame(width: 96, alignment: .trailing)

            Button(timer.paused ? "Resume" : "Pause") {
                store.pauseTimer(timerID)
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .medium))
            .foregroundColor(.accentColor)
            .frame(width: 56, alignment: .center)

            IconButton(symbol: "xmark", help: "Cancel timer") {
                store.cancelTimer(timerID)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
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
