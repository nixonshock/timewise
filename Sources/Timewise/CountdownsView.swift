import SwiftUI

struct CountdownsView: View {
    @ObservedObject var store: ClockStore

    @State private var newTitle = ""
    @State private var newDate = Date()
    @State private var newYearly = false
    @State private var reminderAccess = RemindersBridge.shared.access
    @State private var importNote = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                header
                addCard
                remindersCard
                if store.countdowns.isEmpty {
                    emptyCard
                } else {
                    SectionLabel(text: "Counting down")
                        .padding(.top, 4)
                    VStack(spacing: 8) {
                        ForEach(store.sortedCountdowns) { item in
                            row(item)
                        }
                    }
                }
            }
            .padding(18)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Countdowns")
                .font(.system(size: 19, weight: .semibold))
            Text(subtitle)
                .font(.system(size: 11))
                .foregroundColor(.secondary)
        }
    }

    private var subtitle: String {
        let total = store.countdowns.count
        let pinned = store.countdowns.filter { $0.inMenuBar }.count
        if total == 0 { return "Days until a trip, a renewal, or a reminder that has a due date." }
        return "\(total) tracked · \(pinned) in the menu bar"
    }

    // MARK: - Add

    private var addCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(text: "Add a date")
                HStack(spacing: 8) {
                    TextField("What is it? — “SG trip”, “Road tax”, “Jamie’s birthday”", text: $newTitle)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color(nsColor: .controlBackgroundColor))
                        )

                    DatePicker("", selection: $newDate, displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.field)
                        .frame(width: 108)

                    Button("Add") {
                        store.addCountdown(title: newTitle, date: newDate, yearly: newYearly)
                        newTitle = ""
                        newYearly = false
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.accentColor)
                    .disabled(newTitle.trimmingCharacters(in: .whitespaces).isEmpty)
                    .opacity(newTitle.trimmingCharacters(in: .whitespaces).isEmpty ? 0.4 : 1)
                }

                Toggle("Repeats every year (birthdays, renewals)", isOn: $newYearly)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .font(.system(size: 11))
            }
        }
    }

    // MARK: - Reminders

    private var remindersCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(text: "Reminders")
                Text(reminderBlurb)
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 10) {
                    switch reminderAccess {
                    case .denied:
                        Button("Open Reminders privacy settings") {
                            RemindersBridge.shared.openPrivacySettings()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.accentColor)
                    default:
                        Button(reminderAccess == .granted ? "Refresh from Reminders" : "Connect Reminders") {
                            store.importFromReminders { granted in
                                reminderAccess = RemindersBridge.shared.access
                                importNote = granted
                                    ? "Imported — reminders with a due date now appear below."
                                    : "Permission was not granted."
                            }
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.accentColor)
                    }
                    if !importNote.isEmpty {
                        Text(importNote)
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                }
            }
        }
    }

    private var reminderBlurb: String {
        switch reminderAccess {
        case .granted:
            return "Read-only. Timewise mirrors reminders that carry a due date and never changes your lists. Re-importing refreshes the dates; your stars are kept."
        case .denied:
            return "Reminders access is turned off for Timewise, so nothing can be imported. You can still add dates by hand above."
        case .unknown:
            return "Mirror the reminders that carry a due date, so their countdown sits in the same place as everything else. Read-only — Timewise never edits your lists."
        }
    }

    // MARK: - Rows

    private var emptyCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Text("Nothing counting down")
                    .font(.system(size: 13, weight: .medium))
                Text("Add a date above, or connect Reminders. Star one and it shows in the menu bar as “SG trip in 15d”.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 4)
    }

    private func row(_ item: CountdownItem) -> some View {
        let days = item.daysLeft(from: store.now)
        let urgent = days <= 2
        return HStack(spacing: 12) {
            VStack(spacing: 0) {
                Text("\(abs(days))")
                    .font(.system(size: 20, weight: .semibold).monospacedDigit())
                    .foregroundColor(days < 0 ? .secondary : (urgent ? .orange : .primary))
                Text(abs(days) == 1 ? "day" : "days")
                    .font(.system(size: 8.5))
                    .foregroundColor(.secondary)
            }
            .frame(width: 46, alignment: .center)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.title)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                    if item.source == "reminder" {
                        Text("REMINDERS")
                            .font(.system(size: 8))
                            .kerning(0.4)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(Color.secondary.opacity(0.14)))
                    }
                    if item.yearly {
                        Text("YEARLY")
                            .font(.system(size: 8))
                            .kerning(0.4)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(Color.secondary.opacity(0.14)))
                    }
                }
                Text("\(dateText(item)) · \(item.countdownText(from: store.now))")
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Button {
                store.toggleCountdownInMenuBar(item.id)
            } label: {
                Image(systemName: item.inMenuBar ? "star.fill" : "star")
                    .font(.system(size: 12))
                    .foregroundColor(item.inMenuBar ? .orange : .secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(item.inMenuBar ? "Hide from the menu bar" : "Show in the menu bar")

            IconButton(symbol: "minus.circle", help: "Remove") {
                store.removeCountdown(item.id)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(urgent ? Color.orange.opacity(0.35) : Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private func dateText(_ item: CountdownItem) -> String {
        let f = DateFormatter()
        f.dateFormat = item.yearly ? "d MMM" : "EEE d MMM yyyy"
        return f.string(from: item.nextDate(after: store.now))
    }
}
