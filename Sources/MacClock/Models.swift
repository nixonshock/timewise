import Foundation

struct RepeatRule: Codable, Equatable {
    var kind: String
    var date: Date?
    var weekdays: Set<Int>

    static let daily = RepeatRule(kind: "daily", date: nil, weekdays: [])
    static func weekly(_ days: Set<Int>) -> RepeatRule {
        RepeatRule(kind: "weekly", date: nil, weekdays: days)
    }
    static func once(_ date: Date) -> RepeatRule {
        RepeatRule(kind: "once", date: date, weekdays: [])
    }

    var label: String {
        switch kind {
        case "once":
            guard let d = date else { return "Once" }
            let f = DateFormatter()
            f.dateFormat = "d MMM"
            return "Once · " + f.string(from: d)
        case "weekly":
            if weekdays.isEmpty { return "Weekly" }
            if weekdays.count == 7 { return "Every day" }
            let names = ["", "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
            return weekdays.sorted().map { names[$0] }.joined(separator: " ")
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

struct NextUp {
    var date: Date
    var title: String
    var subtitle: String
    var isTimer: Bool
}
