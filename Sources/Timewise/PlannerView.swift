import AppKit
import SwiftUI

/// Meeting planner: set the call time in one city, read every other city's
/// local time, and see at a glance who is inside business hours.
struct PlannerView: View {
    @ObservedObject var store: ClockStore

    @State private var selected = Date()
    @State private var sourceID = "local"
    @State private var suggestion: (date: Date, good: Int, total: Int)?

    // MARK: - Participants

    private struct Participant: Identifiable {
        var id: String
        var name: String
        var code: String
        var zone: TimeZone
    }

    private var participants: [Participant] {
        var list: [Participant] = []
        let source = sourceParticipant
        list.append(source)
        for city in store.worldCities where city.id != sourceID {
            list.append(Participant(id: city.id, name: city.name, code: city.code, zone: city.timeZone))
        }
        return list
    }

    private var sourceParticipant: Participant {
        if let city = store.worldCities.first(where: { $0.id == sourceID }) {
            return Participant(id: city.id, name: city.name, code: city.code, zone: city.timeZone)
        }
        let zone = TimeZone.current
        return Participant(id: "local", name: "Your city", code: "LOC", zone: zone)
    }

    private var sourceZone: TimeZone { sourceParticipant.zone }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                header
                if store.worldCities.isEmpty {
                    needCities
                } else {
                    controls
                    SectionLabel(text: "Local times")
                        .padding(.top, 4)
                    VStack(spacing: 8) {
                        ForEach(participants) { participant in
                            row(participant)
                        }
                    }
                    slotCard
                }
            }
            .padding(18)
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Plan a call")
                .font(.system(size: 19, weight: .semibold))
            Text("Set the time once — every city follows. Green means someone is at their desk.")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
        }
    }

    private var needCities: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Text("Add some cities first")
                    .font(.system(size: 13, weight: .medium))
                Text("The planner converts between the cities you watch. Switch to Clocks and add a few — Tokyo, London, New York.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 6)
    }

    // MARK: - Controls

    private var controls: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("Time in")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                Picker("", selection: $sourceID) {
                    Text("Your city").tag("local")
                    ForEach(store.worldCities) { city in
                        Text(city.name).tag(city.id)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(width: 170, alignment: .leading)

                Spacer()

                DatePicker("", selection: $selected, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .datePickerStyle(.field)
                    .environment(\.timeZone, sourceZone)
                    .frame(width: 96)
            }

            HStack(spacing: 8) {
                Button {
                    shift(days: -1)
                } label: {
                    Image(systemName: "chevron.left").font(.system(size: 10, weight: .semibold))
                }
                .buttonStyle(.plain)
                .foregroundColor(.accentColor)

                Text(sourceDateText)
                    .font(.system(size: 12, weight: .medium))
                    .frame(minWidth: 150, alignment: .center)

                Button {
                    shift(days: 1)
                } label: {
                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                }
                .buttonStyle(.plain)
                .foregroundColor(.accentColor)

                Spacer()

                Button("Now") {
                    selected = Date()
                    suggestion = nil
                }
                .buttonStyle(.plain)
                .font(.system(size: 11))
                .foregroundColor(.accentColor)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private var sourceDateText: String {
        let f = DateFormatter()
        f.timeZone = sourceZone
        f.dateFormat = "EEE d MMM"
        return "on \(f.string(from: selected))"
    }

    private func shift(days: Int) {
        selected = selected.addingTimeInterval(Double(days) * 86_400)
        suggestion = nil
    }

    // MARK: - Rows

    private func row(_ participant: Participant) -> some View {
        let local = localParts(for: participant)
        let band = self.band(hour: local.hour, weekday: local.weekday)
        return HStack(spacing: 12) {
            Image(systemName: icon(daytime: local.hour >= 6 && local.hour < 18))
                .font(.system(size: 15))
                .foregroundColor(local.hour >= 6 && local.hour < 18 ? .orange : .indigo)
                .frame(width: 22)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(participant.name)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                    if participant.id == "local" {
                        Text("you")
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(Color.secondary.opacity(0.14)))
                    }
                }
                Text("\(participant.code) · \(dayText(for: participant))")
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
            }

            Spacer(minLength: 8)

            Text(band.label)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundColor(band.color)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Capsule().fill(band.color.opacity(0.14)))

            Text(timeText(for: participant))
                .font(.system(size: 20, weight: .medium).monospacedDigit())
                .foregroundColor(band.color)
                .frame(width: 92, alignment: .trailing)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(band.color.opacity(0.65))
                .frame(width: 3)
                .padding(.vertical, 9)
                .padding(.leading, 1)
        }
    }

    // MARK: - Slot finder

    private var slotCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: 11))
                    .foregroundColor(.accentColor)
                Text(slotHeadline)
                    .font(.system(size: 12, weight: .medium))
                Spacer()
                if suggestion != nil {
                    Button("Use it") {
                        if let slot = suggestion?.date { selected = slot }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.accentColor)
                } else {
                    Button("Find a slot") {
                        suggestion = findBestSlot()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.accentColor)
                }
            }
            Text(slotDetail)
                .font(.system(size: 10.5))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.accentColor.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.accentColor.opacity(0.30), lineWidth: 1)
        )
        .padding(.top, 2)
    }

    private var slotHeadline: String {
        guard let suggestion = suggestion else {
            return "Find a slot everyone can make"
        }
        let f = DateFormatter()
        f.timeZone = sourceZone
        f.dateFormat = "EEE HH:mm"
        return "Best: \(f.string(from: suggestion.date)) in \(sourceParticipant.name)"
    }

    private var slotDetail: String {
        guard let suggestion = suggestion else {
            return "Scans the next three days in 15-minute steps and picks the earliest time when the most cities are inside 09:00–18:00 on a weekday."
        }
        let names = participants.filter { isBusinessHours(suggestion.date, in: $0.zone) }.map { $0.name }
        if names.count == participants.count {
            return "All \(participants.count) cities are in business hours: \(names.joined(separator: ", "))."
        }
        return "\(names.count) of \(participants.count) in business hours: \(names.joined(separator: ", "))."
    }

    private func findBestSlot() -> (date: Date, good: Int, total: Int)? {
        let zones = participants.map { $0.zone }
        var best: (date: Date, good: Int, total: Int)?
        var candidate = Date().addingTimeInterval(900)
        let limit = Date().addingTimeInterval(72 * 3600)
        while candidate < limit {
            let good = zones.filter { isBusinessHours(candidate, in: $0) }.count
            if best == nil || good > (best?.good ?? 0) {
                best = (candidate, good, zones.count)
            }
            if good == zones.count { break }
            candidate = candidate.addingTimeInterval(900)
        }
        return best
    }

    // MARK: - Helpers

    private func localParts(for participant: Participant) -> (hour: Int, weekday: Int) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = participant.zone
        let comps = calendar.dateComponents([.hour, .weekday], from: selected)
        return (comps.hour ?? 0, comps.weekday ?? 1)
    }

    private func timeText(for participant: Participant) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.timeZone = participant.zone
        f.dateFormat = "HH:mm"
        return f.string(from: selected)
    }

    private func dayText(for participant: Participant) -> String {
        var theirCalendar = Calendar(identifier: .gregorian)
        theirCalendar.timeZone = participant.zone
        var sourceCalendar = Calendar(identifier: .gregorian)
        sourceCalendar.timeZone = sourceZone
        let a = sourceCalendar.startOfDay(for: selected)
        let b = theirCalendar.startOfDay(for: selected)
        let days = Int((b.timeIntervalSince(a) / 86_400).rounded())
        switch days {
        case 1: return "next day"
        case -1: return "previous day"
        default: return "same day"
        }
    }

    private func icon(daytime: Bool) -> String {
        daytime ? "sun.max.fill" : "moon.stars.fill"
    }

    private func band(hour: Int, weekday: Int) -> (label: String, color: Color) {
        let weekend = weekday == 1 || weekday == 7
        if hour >= 9 && hour < 18 {
            return weekend ? ("weekend", .orange) : ("business hours", .green)
        }
        if hour >= 7 && hour < 9 { return ("early", .orange) }
        if hour >= 18 && hour < 22 { return ("evening", .orange) }
        return ("night", .red)
    }

    private func isBusinessHours(_ date: Date, in zone: TimeZone) -> Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let comps = calendar.dateComponents([.hour, .weekday], from: date)
        guard let hour = comps.hour, let weekday = comps.weekday else { return false }
        guard !(weekday == 1 || weekday == 7) else { return false }
        return hour >= 9 && hour < 18
    }
}
