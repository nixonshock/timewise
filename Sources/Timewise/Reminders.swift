import AppKit
import EventKit
import Foundation

/// Read-only access to Reminders. Timewise never writes to the user's lists —
/// it only mirrors reminders that carry a due date, so the countdown stays
/// honest about what Apple already knows.
final class RemindersBridge {
    static let shared = RemindersBridge()

    enum Access {
        case unknown
        case granted
        case denied
    }

    private let eventStore = EKEventStore()

    var access: Access {
        switch EKEventStore.authorizationStatus(for: .reminder) {
        case .denied, .restricted:
            return .denied
        default:
            break
        }
        if #available(macOS 14.0, *) {
            return EKEventStore.authorizationStatus(for: .reminder) == .fullAccess ? .granted : .unknown
        } else {
            return EKEventStore.authorizationStatus(for: .reminder) == .authorized ? .granted : .unknown
        }
    }

    func requestAccess(_ completion: @escaping (Bool) -> Void) {
        if #available(macOS 14.0, *) {
            eventStore.requestFullAccessToReminders { granted, _ in
                DispatchQueue.main.async { completion(granted) }
            }
        } else {
            eventStore.requestAccess(to: .reminder) { granted, _ in
                DispatchQueue.main.async { completion(granted) }
            }
        }
    }

    /// Reminders that are not done and carry a due date, as countdown items.
    func fetchDue(_ completion: @escaping ([CountdownItem]) -> Void) {
        let predicate = eventStore.predicateForReminders(in: nil)
        eventStore.fetchReminders(matching: predicate) { reminders in
            let calendar = Calendar.current
            var items: [CountdownItem] = []
            for reminder in reminders ?? [] {
                guard !reminder.isCompleted else { continue }
                guard let comps = reminder.dueDateComponents,
                      let date = calendar.date(from: comps) else { continue }
                items.append(
                    CountdownItem(
                        title: reminder.title ?? "Reminder",
                        date: date,
                        yearly: false,
                        inMenuBar: false,
                        source: "reminder",
                        reminderID: reminder.calendarItemIdentifier
                    )
                )
            }
            let sorted = items.sorted { $0.date < $1.date }
            DispatchQueue.main.async { completion(sorted) }
        }
    }

    func openPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Reminders") {
            NSWorkspace.shared.open(url)
        }
    }
}
