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
            VStack(alignment: .leading, spacing: 12) {
                header
                LooseAlarmsCard(store: store)
                ForEach(store.groups) { group in
                    GroupCard(store: store, groupID: group.id)
                }
                if store.groups.isEmpty && store.looseAlarms.isEmpty {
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
                }
            }
            .padding(18)
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Alarms")
                    .font(.system(size: 19, weight: .semibold))
                Text("\(store.enabledAlarmCount) active · next \(store.nextUpText())")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            Spacer()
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
            .padding(.leading, 10)
        }
    }
}

/// Alarms that live on their own, outside every group.
struct LooseAlarmsCard: View {
    @ObservedObject var store: ClockStore

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                Image(systemName: "bell.fill")
                    .font(.system(size: 10))
                    .foregroundColor(.accentColor)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(Color.accentColor.opacity(0.16)))

                VStack(alignment: .leading, spacing: 0) {
                    Text("Individual alarms")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Not part of any group")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }

                Text("\(store.looseAlarms.count)")
                    .font(.system(size: 10, weight: .medium).monospacedDigit())
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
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
            .padding(.vertical, 10)

            Divider().opacity(0.5)

            if store.looseAlarms.isEmpty {
                Text("No individual alarms.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
            } else {
                ForEach(store.looseAlarms) { alarm in
                    AlarmRow(store: store, alarmID: alarm.id)
                    Divider().opacity(0.3).padding(.leading, 40)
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
                    Color.accentColor.opacity(0.45),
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
                    Divider().opacity(0.5)
                    if group.alarms.isEmpty {
                        Text("No alarms in this group yet.")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                    }
                    ForEach(group.alarms) { alarm in
                        AlarmRow(store: store, alarmID: alarm.id)
                        Divider().opacity(0.3).padding(.leading, 40)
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
                    .frame(width: 18, height: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            CheckCircle(isOn: group.enabled) {
                store.updateGroup(groupID) { $0.enabled.toggle() }
            }

            TextField("Group name", text: Binding(
                get: { store.group(groupID)?.name ?? "" },
                set: { value in store.updateGroup(groupID) { $0.name = value } }
            ))
            .textFieldStyle(.plain)
            .font(.system(size: 13, weight: .semibold))
            .frame(width: 180)

            Text("GROUP")
                .font(.system(size: 8.5, weight: .semibold))
                .kerning(0.5)
                .foregroundColor(alarmGroupColor(groupID))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Capsule().fill(alarmGroupColor(groupID).opacity(0.15)))

            Text("\(group.alarms.count)")
                .font(.system(size: 10, weight: .medium).monospacedDigit())
                .foregroundColor(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Capsule().fill(Color.secondary.opacity(0.12)))

            Spacer()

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
        .padding(.vertical, 10)
    }

    private var addAlarmRow: some View {
        Button {
            store.addAlarm(to: groupID)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "plus.circle").font(.system(size: 12))
                Text("Add alarm").font(.system(size: 12))
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundColor(.accentColor)
    }
}

struct AlarmRow: View {
    @ObservedObject var store: ClockStore
    var alarmID: UUID

    // Apple Clock order: Monday first.
    private let daySymbols = ["M", "T", "W", "T", "F", "S", "S"]
    private let weekdayOrder = [2, 3, 4, 5, 6, 7, 1]

    var body: some View {
        if let alarm = store.alarm(alarmID) {
            row(alarm)
        }
    }

    private func row(_ alarm: Alarm) -> some View {
        VStack(alignment: .leading, spacing: 6) {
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
                .frame(width: 160)

                DatePicker("", selection: Binding(
                    get: { store.timeDate(alarmID) },
                    set: { store.setTime(alarmID, $0) }
                ), displayedComponents: .hourAndMinute)
                .labelsHidden()
                .datePickerStyle(.stepperField)
                .frame(width: 86)

                repeatPicker(alarm)

                if alarm.rule.kind == "weekly" {
                    weekdayChips(alarm)
                } else if alarm.rule.kind == "once" {
                    onceDatePicker(alarm)
                }

                Spacer(minLength: 4)

                Text(alarm.rule.label)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .lineLimit(1)

                IconButton(symbol: "trash", help: "Delete alarm") {
                    confirmDelete(
                        title: "Delete “\(alarm.name)”?",
                        message: "This alarm is removed. This cannot be undone."
                    ) {
                        store.deleteAlarm(alarmID)
                    }
                }
            }

            if alarm.rule.kind == "interval" {
                intervalControls(alarm)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .opacity(alarm.enabled ? 1 : 0.55)
    }

    private func intervalControls(_ alarm: Alarm) -> some View {
        HStack(spacing: 8) {
            Text("Every")
                .font(.system(size: 11))
                .foregroundColor(.secondary)

            TextField("4", value: Binding(
                get: { store.intervalValue(alarmID) },
                set: { store.setIntervalValue(alarmID, $0) }
            ), format: .number)
            .textFieldStyle(.roundedBorder)
            .multilineTextAlignment(.center)
            .font(.system(size: 12).monospacedDigit())
            .frame(width: 52)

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
            .frame(width: 82)

            Text("from \(alarm.timeText) each day")
                .font(.system(size: 10))
                .foregroundColor(.secondary)

            Spacer()
        }
        .padding(.leading, 31)
    }

    private func repeatPicker(_ alarm: Alarm) -> some View {
        Picker("", selection: Binding(
            get: { store.alarm(alarmID)?.rule.kind ?? "daily" },
            set: { kind in
                store.updateAlarm(alarmID) { item in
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
            Text("Once").tag("once")
            Text("Daily").tag("daily")
            Text("Custom").tag("weekly")
            Text("Interval").tag("interval")
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .frame(width: 88)
    }

    private func weekdayChips(_ alarm: Alarm) -> some View {
        HStack(spacing: 2) {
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
