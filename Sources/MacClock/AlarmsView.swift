import AppKit
import SwiftUI

struct AlarmsView: View {
    @ObservedObject var store: ClockStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                header
                ForEach(store.groups) { group in
                    GroupCard(store: store, groupID: group.id)
                }
                if store.groups.isEmpty {
                    Card {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("No alarm groups yet")
                                .font(.system(size: 13, weight: .medium))
                            Text("A group holds related alarms — for example “Eat Medicine” with three reminders a day.")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                            Button("Create the first group") { store.addGroup() }
                                .buttonStyle(.plain)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.accentColor)
                                .padding(.top, 2)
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
                store.addGroup()
            } label: {
                Label("New group", systemImage: "plus")
                    .font(.system(size: 12))
            }
            .buttonStyle(.plain)
            .foregroundColor(.accentColor)
        }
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
            .opacity(group.enabled ? 1 : 0.62)
        }
    }

    private func headerRow(_ group: AlarmGroup) -> some View {
        HStack(spacing: 8) {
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
            .frame(width: 200)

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

    private let daySymbols = ["S", "M", "T", "W", "T", "F", "S"]
    private let weekdayNumbers = [1, 2, 3, 4, 5, 6, 7]

    var body: some View {
        if let alarm = store.alarm(alarmID) {
            row(alarm)
        }
    }

    private func row(_ alarm: Alarm) -> some View {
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
                    message: "This alarm is removed from the group. This cannot be undone."
                ) {
                    store.deleteAlarm(alarmID)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .opacity(alarm.enabled ? 1 : 0.55)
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
                }
            }
        )) {
            Text("Once").tag("once")
            Text("Daily").tag("daily")
            Text("Weekly").tag("weekly")
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .frame(width: 88)
    }

    private func weekdayChips(_ alarm: Alarm) -> some View {
        HStack(spacing: 2) {
            ForEach(Array(weekdayNumbers.enumerated()), id: \.offset) { index, day in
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
