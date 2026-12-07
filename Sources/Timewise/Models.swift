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

    init(name: String, hour: Int, minute: Int) {
        self.name = name
        self.hour = hour
        self.minute = minute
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

    init(name: String) {
        self.name = name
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
}

struct NextUp: Identifiable {
    var date: Date
    var title: String
    var subtitle: String
    var isTimer: Bool

    var id: String { title + "|" + subtitle + "|" + String(date.timeIntervalSince1970) }
}
