import AppKit
import SwiftUI

/// A stable colour per group, so a group is recognisable at a glance.
func alarmGroupColor(_ id: UUID) -> Color {
    let palette: [Color] = [.blue, .purple, .pink, .orange, .green, .teal, .indigo]
    let index = id.uuidString.unicodeScalars.reduce(0) { (($0 + Int($1.value)) % palette.count) }
    return palette[index]
}

struct AlarmsView: View {
    @ObservedObject var store: ClockStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                header

                if store.groups.isEmpty && store.looseAlarms.isEmpty {
                    emptyCard
                } else {
                    SectionLabel(text: "Individual")
                        .padding(.top, 6)
                    LooseAlarmsCard(store: store)

                    if !store.groups.isEmpty {
                        SectionLabel(text: "Groups")
                            .padding(.top, 8)
                        ForEach(store.groups) { group in
                            GroupCard(store: store, groupID: group.id)
                        }
                    }
                }
            }
            .padding(18)
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Alarms")
                    .font(.system(size: 19, weight: .semibold))
                Text("\(store.enabledAlarmCount) active · next \(store.nextUpText())")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            HStack(spacing: 12) {
                Button {
                    store.addLooseAlarm()
                } label: {
                    Label("New alarm", systemImage: "plus")
                        .font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .foregroundColor(.accentColor)

                Button {
                    store.addGroup()
                } label: {
                    Label("New group", systemImage: "plus.square.on.square")
                        .font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .foregroundColor(.accentColor)
            }
            .padding(.top, 3)
        }
    }

    private var emptyCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Text("Nothing scheduled yet")
                    .font(.system(size: 13, weight: .medium))
                Text("Add a single alarm with “New alarm”, or group related ones — for example “Eat Medicine” with three reminders a day.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 6)
    }
}

/// Alarms that live on their own, outside every group.
struct LooseAlarmsCard: View {
    @ObservedObject var store: ClockStore

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "bell.fill")
                    .font(.system(size: 10))
                    .foregroundColor(.accentColor)
                Text("Outside any group")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                Text("\(store.looseAlarms.count)")
                    .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(Color.secondary.opacity(0.12)))
                Spacer()
                Button {
                    store.addLooseAlarm()
                } label: {
                    Label("Add alarm", systemImage: "plus")
                        .font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .foregroundColor(.accentColor)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            if store.looseAlarms.isEmpty {
                Text("No individual alarms.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 10)
            } else {
                Divider().opacity(0.4)
                ForEach(store.looseAlarms) { alarm in
                    AlarmRow(store: store, alarmID: alarm.id)
                    if alarm.id != store.looseAlarms.last?.id {
                        Divider().opacity(0.22).padding(.leading, 42)
                    }
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.accentColor.opacity(0.05))
        )
        .overlay(
            // Dashed accent border: loose alarms read as "not in a group".
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    Color.accentColor.opacity(0.40),
                    style: StrokeStyle(lineWidth: 1, dash: [5, 3])
                )
        )
    }
}

struct GroupCard: View {
    @ObservedObject var store: ClockStore
    var groupID: UUID

    var body: some View {
        if let group = store.group(groupID) {
            VStack(spacing: 0) {
                headerRow(group)
                if group.open {
                    Divider().opacity(0.4)
                    groupScheduleRow(group)
                    Divider().opacity(0.4)
                    if group.alarms.isEmpty {
                        Text("No alarms in this group yet.")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                    }
                    ForEach(group.alarms) { alarm in
                        AlarmRow(store: store, alarmID: alarm.id, groupID: groupID)
                        if alarm.id != group.alarms.last?.id {
                            Divider().opacity(0.22).padding(.leading, 42)
                        }
                    }
                    addAlarmRow
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .overlay(alignment: .leading) {
                // Solid coloured spine — the visual signature of a group.
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(alarmGroupColor(groupID).opacity(0.8))
                    .frame(width: 3)
                    .padding(.vertical, 10)
                    .padding(.leading, 1)
            }
            .opacity(group.enabled ? 1 : 0.62)
        }
    }

    private func headerRow(_ group: AlarmGroup) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(alarmGroupColor(groupID))
                .frame(width: 9, height: 9)

            Button {
                store.updateGroup(groupID) { $0.open.toggle() }
            } label: {
                Image(systemName: group.open ? "chevron.down" : "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(.secondary)
                    .frame(width: 16, height: 16)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            CheckCircle(isOn: group.enabled) {
                store.updateGroup(groupID) { $0.enabled.toggle() }
            }

            VStack(alignment: .leading, spacing: 1) {
                TextField("Group name", text: Binding(
                    get: { store.group(groupID)?.name ?? "" },
                    set: { value in store.updateGroup(groupID) { $0.name = value } }
                ))
                .textFieldStyle(.plain)
                .font(.system(size: 13, weight: .semibold))
                .frame(minWidth: 80, maxWidth: 200, alignment: .leading)

                Text(statsText(group))
                    .font(.system(size: 9.5))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Text("GROUP")
                .font(.system(size: 8.5, weight: .semibold))
                .kerning(0.5)
                .foregroundColor(alarmGroupColor(groupID))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Capsule().fill(alarmGroupColor(groupID).opacity(0.15)))

            Text("\(group.alarms.count)")
                .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                .foregroundColor(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(Capsule().fill(Color.secondary.opacity(0.12)))

            Spacer(minLength: 6)

            Button {
                store.updateGroup(groupID) { $0.open = true }
                store.addAlarm(to: groupID)
            } label: {
                Label("Add alarm", systemImage: "plus")
                    .font(.system(size: 11))
            }
            .buttonStyle(.plain)
            .foregroundColor(.accentColor)

            IconButton(symbol: "trash", help: "Delete group") {
                confirmDelete(
                    title: "Delete “\(group.name)”?",
                    message: "Every alarm inside this group is removed. This cannot be undone."
                ) {
                    store.deleteGroup(groupID)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }

    private func statsText(_ group: AlarmGroup) -> String {
        let stats = store.groupStats(group)
        var parts: [String] = []
        if let next = stats.next {
            parts.append("next \(store.clockText(next))")
        } else {
            parts.append("done for today")
        }
        parts.append("\(stats.today)× today")
        if let last = stats.last {
            let f = DateFormatter()
            f.dateFormat = "d MMM HH:mm"
            parts.append("last \(f.string(from: last))")
        }
        return parts.joined(separator: " · ")
    }

    /// The group owns the schedule; every alarm either follows it or overrides.
    private func groupScheduleRow(_ group: AlarmGroup) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text("Schedule")
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .frame(width: 54, alignment: .leading)

                Picker("", selection: Binding(
                    get: { store.group(groupID)?.rule.kind ?? "daily" },
                    set: { store.setGroupScheduleKind(groupID, $0) }
                )) {
                    Text("Daily").tag("daily")
                    Text("Custom").tag("weekly")
                    Text("Interval").tag("interval")
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .controlSize(.small)
                .frame(width: 84, alignment: .leading)

                if group.rule.kind == "weekly" {
                    HStack(spacing: 3) {
                        ForEach(0..<7, id: \.self) { index in
                            let day = [2, 3, 4, 5, 6, 7, 1][index]
                            WeekdayChip(symbol: ["M", "T", "W", "T", "F", "S", "S"][index],
                                        isOn: group.rule.weekdays.contains(day)) {
                                store.toggleGroupWeekday(groupID, day)
                            }
                        }
                    }
                } else if group.rule.kind == "interval" {
                    TextField("4", value: Binding(
                        get: { store.groupIntervalValue(groupID) },
                        set: { store.setGroupIntervalValue(groupID, $0) }
                    ), format: .number)
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.center)
                    .font(.system(size: 11).monospacedDigit())
                    .frame(width: 44)

                    Picker("", selection: Binding(
                        get: { store.group(groupID)?.rule.intervalUnit ?? "hour" },
                        set: { store.setGroupIntervalUnit(groupID, $0) }
                    )) {
                        Text("min").tag("min")
                        Text("hour").tag("hour")
                        Text("day").tag("day")
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .controlSize(.small)
                    .frame(width: 74, alignment: .leading)

                    Text("alarms keep their own start time")
                        .font(.system(size: 9.5))
                        .foregroundColor(.secondary)
                } else {
                    Text("Every day")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                }

                Spacer(minLength: 0)
            }

            HStack(spacing: 8) {
                Text("Rings")
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .frame(width: 54, alignment: .leading)

                Toggle("", isOn: Binding(
                    get: { store.group(groupID)?.routineEnabled ?? false },
                    set: { store.setRoutineEnabled(groupID, $0) }
                ))
                .toggleStyle(.switch)
                .controlSize(.mini)
                .labelsHidden()

                if group.routineEnabled {
                    hourPicker(group.routineStart) { store.setRoutine(groupID, start: $0, end: group.routineEnd) }
                    Text("to")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                    hourPicker(group.routineEnd) { store.setRoutine(groupID, start: group.routineStart, end: $0) }
                    Text("only inside this window — silent outside")
                        .font(.system(size: 9.5))
                        .foregroundColor(.secondary)
                } else {
                    Text("interval alarms may ring any hour")
                        .font(.system(size: 9.5))
                        .foregroundColor(.secondary)
                }

                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func hourPicker(_ hour: Int, onChange: @escaping (Int) -> Void) -> some View {
        Picker("", selection: Binding(get: { hour }, set: onChange)) {
            ForEach(0..<24, id: \.self) { value in
                Text(String(format: "%02d:00", value)).tag(value)
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .controlSize(.small)
        .frame(width: 74, alignment: .leading)
    }

    private var addAlarmRow: some View {
        Button {
            store.addAlarm(to: groupID)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "plus.circle").font(.system(size: 11))
                Text("Add alarm").font(.system(size: 11))
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundColor(.accentColor)
    }
}

/// Two lines per alarm: name + time on top, the repeat on a quiet second line.
struct AlarmRow: View {
    @ObservedObject var store: ClockStore
    var alarmID: UUID
    var groupID: UUID? = nil

    // Apple Clock order: Monday first.
    private let daySymbols = ["M", "T", "W", "T", "F", "S", "S"]
    private let weekdayOrder = [2, 3, 4, 5, 6, 7, 1]

    var body: some View {
        if let alarm = store.alarm(alarmID) {
            row(alarm)
        }
    }

    private func row(_ alarm: Alarm) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 9) {
                CheckCircle(isOn: alarm.enabled) {
                    store.updateAlarm(alarmID) { $0.enabled.toggle() }
                }

                TextField("Alarm name", text: Binding(
                    get: { store.alarm(alarmID)?.name ?? "" },
                    set: { value in store.updateAlarm(alarmID) { $0.name = value } }
                ))
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .frame(maxWidth: 260, alignment: .leading)

                Spacer(minLength: 8)

                DatePicker("", selection: Binding(
                    get: { store.timeDate(alarmID) },
                    set: { store.setTime(alarmID, $0) }
                ), displayedComponents: .hourAndMinute)
                .labelsHidden()
                .datePickerStyle(.stepperField)
                .frame(width: 96, alignment: .trailing)

                IconButton(symbol: "trash", help: "Delete alarm") {
                    confirmDelete(
                        title: "Delete “\(alarm.name)”?",
                        message: "This alarm is removed. This cannot be undone."
                    ) {
                        store.deleteAlarm(alarmID)
                    }
                }
            }

            HStack(spacing: 8) {
                repeatMenu(alarm)
                detailLine(alarm)
                Spacer(minLength: 0)
            }
            .padding(.leading, 31)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .opacity(alarm.enabled ? 1 : 0.55)
    }

    private func repeatMenu(_ alarm: Alarm) -> some View {
        Picker("", selection: Binding(
            get: {
                guard let current = store.alarm(alarmID) else { return "daily" }
                return (current.inheritsSchedule && groupID != nil) ? "group" : current.rule.kind
            },
            set: { kind in
                if kind == "group" {
                    store.updateAlarm(alarmID) { $0.inheritsSchedule = true }
                    return
                }
                store.updateAlarm(alarmID) { item in
                    item.inheritsSchedule = false
                    item.rule.kind = kind
                    if kind == "once" && item.rule.date == nil {
                        item.rule.date = Calendar.current.startOfDay(for: Date())
                    }
                    if kind == "weekly" && item.rule.weekdays.isEmpty {
                        item.rule.weekdays = [Calendar.current.component(.weekday, from: Date())]
                    }
                    if kind == "interval" {
                        if item.rule.intervalValue == nil { item.rule.intervalValue = 4 }
                        if item.rule.intervalUnit == nil { item.rule.intervalUnit = "hour" }
                    }
                }
            }
        )) {
            if groupID != nil {
                Text("Group schedule").tag("group")
            }
            Text("Once").tag("once")
            Text("Daily").tag("daily")
            Text("Custom").tag("weekly")
            Text("Interval").tag("interval")
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .controlSize(.small)
        .frame(width: 108, alignment: .leading)
    }

    @ViewBuilder private func detailLine(_ alarm: Alarm) -> some View {
        if alarm.inheritsSchedule, let gid = groupID, let group = store.group(gid) {
            Text("Follows the group · \(group.rule.shortLabel)")
                .font(.system(size: 10.5))
                .foregroundColor(.secondary)
        } else {
            switch alarm.rule.kind {
        case "weekly":
            weekdayChips(alarm)
        case "once":
            HStack(spacing: 6) {
                Text("on")
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                onceDatePicker(alarm)
            }
        case "interval":
            HStack(spacing: 6) {
                Text("every")
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                TextField("4", value: Binding(
                    get: { store.intervalValue(alarmID) },
                    set: { store.setIntervalValue(alarmID, $0) }
                ), format: .number)
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.center)
                .font(.system(size: 11).monospacedDigit())
                .frame(width: 44)

                Picker("", selection: Binding(
                    get: { store.alarm(alarmID)?.rule.intervalUnit ?? "hour" },
                    set: { unit in
                        store.updateAlarm(alarmID) { item in
                            item.rule.intervalUnit = unit
                            item.rule.kind = "interval"
                        }
                    }
                )) {
                    Text("min").tag("min")
                    Text("hour").tag("hour")
                    Text("day").tag("day")
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .controlSize(.small)
                .frame(width: 74, alignment: .leading)

                Text("from \(alarm.timeText) each day")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
            }
        default:
            Text("Every day")
                .font(.system(size: 10.5))
                .foregroundColor(.secondary)
            }
        }
    }

    private func weekdayChips(_ alarm: Alarm) -> some View {
        HStack(spacing: 3) {
            ForEach(0..<7, id: \.self) { index in
                let day = weekdayOrder[index]
                WeekdayChip(symbol: daySymbols[index], isOn: alarm.rule.weekdays.contains(day)) {
                    store.toggleWeekday(alarmID, day)
                }
            }
        }
    }

    private func onceDatePicker(_ alarm: Alarm) -> some View {
        DatePicker("", selection: Binding(
            get: { store.alarm(alarmID)?.rule.date ?? Date() },
            set: { date in
                store.updateAlarm(alarmID) { item in
                    item.rule.date = Calendar.current.startOfDay(for: date)
                }
            }
        ), displayedComponents: .date)
        .labelsHidden()
        .datePickerStyle(.compact)
        .frame(width: 104)
    }
}

func confirmDelete(title: String, message: String, action: @escaping () -> Void) {
    let alert = NSAlert()
    alert.messageText = title
    alert.informativeText = message
    alert.alertStyle = .warning
    alert.addButton(withTitle: "Delete")
    alert.addButton(withTitle: "Cancel")
    if alert.runModal() == .alertFirstButtonReturn {
        action()
    }
}
