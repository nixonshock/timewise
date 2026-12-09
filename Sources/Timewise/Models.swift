import Foundation

struct RepeatRule: Codable, Equatable {
    var kind: String
    var date: Date?
    var weekdays: Set<Int>
    var intervalValue: Int?
    var intervalUnit: String?

    static let daily = RepeatRule(kind: "daily", date: nil, weekdays: [], intervalValue: nil, intervalUnit: nil)
    static func weekly(_ days: Set<Int>) -> RepeatRule {
        RepeatRule(kind: "weekly", date: nil, weekdays: days, intervalValue: nil, intervalUnit: nil)
    }
    static func once(_ date: Date) -> RepeatRule {
        RepeatRule(kind: "once", date: date, weekdays: [], intervalValue: nil, intervalUnit: nil)
    }
    static func interval(_ value: Int, _ unit: String) -> RepeatRule {
        RepeatRule(kind: "interval", date: nil, weekdays: [], intervalValue: value, intervalUnit: unit)
    }

    var intervalMinutes: Int {
        let value = max(1, intervalValue ?? 1)
        switch intervalUnit ?? "hour" {
        case "min":
            return value
        case "day":
            return value * 1440
        default:
            return value * 60
        }
    }

    var unitLabel: String {
        let value = intervalValue ?? 1
        switch intervalUnit ?? "hour" {
        case "min":
            return value == 1 ? "minute" : "minutes"
        case "day":
            return value == 1 ? "day" : "days"
        default:
            return value == 1 ? "hour" : "hours"
        }
    }

    var label: String {
        switch kind {
        case "once":
            guard let d = date else { return "Once" }
            let f = DateFormatter()
            f.dateFormat = "d MMM"
            return "Once · " + f.string(from: d)
        case "weekly":
            if weekdays.isEmpty { return "Custom" }
            if weekdays.count == 7 { return "Every day" }
            let names = [1: "Sun", 2: "Mon", 3: "Tue", 4: "Wed", 5: "Thu", 6: "Fri", 7: "Sat"]
            let order = [2, 3, 4, 5, 6, 7, 1]
            let picked = order.filter { weekdays.contains($0) }.compactMap { names[$0] }
            return picked.joined(separator: " ")
        case "interval":
            return "Every \(intervalValue ?? 1) \(unitLabel)"
        default:
            return "Daily"
        }
    }

    /// Short version for a group header: "Mon Tue … Fri", "Daily", "Every 4 h".
    var shortLabel: String {
        switch kind {
        case "weekly":
            if weekdays.isEmpty { return "No days" }
            if weekdays.count == 7 { return "Every day" }
            let letters = [1: "Sun", 2: "Mon", 3: "Tue", 4: "Wed", 5: "Thu", 6: "Fri", 7: "Sat"]
            let order = [2, 3, 4, 5, 6, 7, 1]
            return order.filter { weekdays.contains($0) }.compactMap { letters[$0] }.joined(separator: " ")
        case "interval":
            let unit: String
            switch intervalUnit ?? "hour" {
            case "min": unit = "m"
            case "day": unit = "d"
            default: unit = "h"
            }
            return "Every \(intervalValue ?? 1)\(unit)"
        case "once":
            return "Once"
        default:
            return "Daily"
        }
    }
}

struct Alarm: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var hour: Int
    var minute: Int
    var rule = RepeatRule.daily
    var enabled = true
    var speak = true
    var lastFired: Date?
    /// When true the alarm follows its group's schedule instead of its own rule.
    var inheritsSchedule = false

    init(name: String, hour: Int, minute: Int) {
        self.name = name
        self.hour = hour
        self.minute = minute
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, hour, minute, rule, enabled, speak, lastFired, inheritsSchedule
    }

    /// Tolerant decoding: an alarm saved by an older build must survive the
    /// addition of new fields, otherwise the whole array decode fails and the
    /// user's alarms disappear.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        name = (try? c.decode(String.self, forKey: .name)) ?? "Alarm"
        hour = (try? c.decode(Int.self, forKey: .hour)) ?? 9
        minute = (try? c.decode(Int.self, forKey: .minute)) ?? 0
        rule = (try? c.decode(RepeatRule.self, forKey: .rule)) ?? .daily
        enabled = (try? c.decode(Bool.self, forKey: .enabled)) ?? true
        speak = (try? c.decode(Bool.self, forKey: .speak)) ?? true
        lastFired = try? c.decode(Date.self, forKey: .lastFired)
        // Absent means "written before groups had schedules" — keep its own rule.
        inheritsSchedule = (try? c.decode(Bool.self, forKey: .inheritsSchedule)) ?? false
    }

    var timeText: String {
        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        let cal = Calendar.current
        let date = cal.date(from: comps) ?? Date()
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }
}

struct AlarmGroup: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var enabled = true
    var open = true
    var alarms: [Alarm] = []
    /// The group owns the schedule; alarms can either follow it or override it.
    var rule = RepeatRule.daily
    /// Quiet hours for interval alarms: no dose before `routineStart` or after
    /// `routineEnd`, and the sequence resumes next morning.
    var routineEnabled = false
    var routineStart = 8
    var routineEnd = 22

    init(name: String) {
        self.name = name
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, enabled, open, alarms, rule, routineEnabled, routineStart, routineEnd
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        name = (try? c.decode(String.self, forKey: .name)) ?? "Group"
        enabled = (try? c.decode(Bool.self, forKey: .enabled)) ?? true
        open = (try? c.decode(Bool.self, forKey: .open)) ?? true
        alarms = (try? c.decode([Alarm].self, forKey: .alarms)) ?? []
        rule = (try? c.decode(RepeatRule.self, forKey: .rule)) ?? .daily
        routineEnabled = (try? c.decode(Bool.self, forKey: .routineEnabled)) ?? false
        routineStart = (try? c.decode(Int.self, forKey: .routineStart)) ?? 8
        routineEnd = (try? c.decode(Int.self, forKey: .routineEnd)) ?? 22
    }
}

struct TimerHistoryItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var minutes: Double
    var startedAt = Date()
}

struct CountdownTimer: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var duration: TimeInterval
    var fireAt: Date?
    var remaining: TimeInterval
    var paused = false
    var createdAt = Date()

    func remaining(at now: Date) -> TimeInterval {
        if paused { return remaining }
        guard let fire = fireAt else { return remaining }
        return max(0, fire.timeIntervalSince(now))
    }
}

struct FlashItem {
    var title: String
    var until: Date
    /// Prayer alerts ring once by design, even when the global nag is on.
    var nagExempt = false
}

/// A snoozed alert: it re-fires once, then goes away.
struct Snooze: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var fireAt: Date
}

/// What was scheduled to ring while the Mac slept or the app was closed.
struct MissedSummary: Identifiable, Equatable {
    var id = UUID()
    var count: Int
    var latestTitle: String
    var latestDate: Date
}

/// A date worth counting down to: a trip, a renewal, a reminder's due date.
struct CountdownItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var date: Date
    /// Birthdays and renewals come round every year.
    var yearly = false
    var inMenuBar = false
    /// "manual" or "reminder" — reminders are refreshed from EventKit.
    var source = "manual"
    var reminderID: String?

    init(title: String, date: Date, yearly: Bool = false, inMenuBar: Bool = false,
         source: String = "manual", reminderID: String? = nil) {
        self.title = title
        self.date = date
        self.yearly = yearly
        self.inMenuBar = inMenuBar
        self.source = source
        self.reminderID = reminderID
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, date, yearly, inMenuBar, source, reminderID
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        title = (try? c.decode(String.self, forKey: .title)) ?? "Countdown"
        date = (try? c.decode(Date.self, forKey: .date)) ?? Date()
        yearly = (try? c.decode(Bool.self, forKey: .yearly)) ?? false
        inMenuBar = (try? c.decode(Bool.self, forKey: .inMenuBar)) ?? false
        source = (try? c.decode(String.self, forKey: .source)) ?? "manual"
        reminderID = try? c.decode(String.self, forKey: .reminderID)
    }

    /// The next time this date comes round. A yearly item that already passed
    /// this year rolls to next year.
    func nextDate(after now: Date, calendar: Calendar = .current) -> Date {
        guard yearly else { return date }
        var comps = calendar.dateComponents([.month, .day, .hour, .minute], from: date)
        comps.year = calendar.component(.year, from: now)
        var candidate = calendar.date(from: comps) ?? date
        if candidate < calendar.startOfDay(for: now) {
            comps.year = (comps.year ?? 0) + 1
            candidate = calendar.date(from: comps) ?? date
        }
        return candidate
    }

    func daysLeft(from now: Date, calendar: Calendar = .current) -> Int {
        let target = calendar.startOfDay(for: nextDate(after: now, calendar: calendar))
        let today = calendar.startOfDay(for: now)
        return calendar.dateComponents([.day], from: today, to: target).day ?? 0
    }

    /// "today", "tomorrow", "in 15d" — the phrase the menu bar and list use.
    func countdownText(from now: Date) -> String {
        let days = daysLeft(from: now)
        switch days {
        case ..<0: return "\(-days)d ago"
        case 0: return "today"
        case 1: return "tomorrow"
        default: return "in \(days)d"
        }
    }
}

struct NextUp: Identifiable {
    var date: Date
    var title: String
    var subtitle: String
    var isTimer: Bool

    var id: String { title + "|" + subtitle + "|" + String(date.timeIntervalSince1970) }
}
