import Foundation

/// A trading session with fixed local hours — the same shape as a business
/// day, just anchored to an exchange's clock instead of a city's habits.
struct MarketSession: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var short: String
    var zoneID: String
    var openMinute: Int
    var closeMinute: Int
    var weekdaysOnly: Bool
    var inMenuBar = false

    init(id: String, name: String, short: String, zoneID: String,
         openMinute: Int, closeMinute: Int, weekdaysOnly: Bool, inMenuBar: Bool = false) {
        self.id = id
        self.name = name
        self.short = short
        self.zoneID = zoneID
        self.openMinute = openMinute
        self.closeMinute = closeMinute
        self.weekdaysOnly = weekdaysOnly
        self.inMenuBar = inMenuBar
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, short, zoneID, openMinute, closeMinute, weekdaysOnly, inMenuBar
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? UUID().uuidString
        name = (try? c.decode(String.self, forKey: .name)) ?? "Session"
        short = (try? c.decode(String.self, forKey: .short)) ?? "SES"
        zoneID = (try? c.decode(String.self, forKey: .zoneID)) ?? "UTC"
        openMinute = (try? c.decode(Int.self, forKey: .openMinute)) ?? 540
        closeMinute = (try? c.decode(Int.self, forKey: .closeMinute)) ?? 1020
        weekdaysOnly = (try? c.decode(Bool.self, forKey: .weekdaysOnly)) ?? true
        inMenuBar = (try? c.decode(Bool.self, forKey: .inMenuBar)) ?? false
    }

    var zone: TimeZone { TimeZone(identifier: zoneID) ?? .current }
    var alwaysOn: Bool { openMinute == closeMinute }

    var hoursText: String {
        if alwaysOn { return "24 hours" }
        return "\(Self.text(openMinute))–\(Self.text(closeMinute))"
    }

    static func text(_ minutes: Int) -> String {
        String(format: "%02d:%02d", (minutes / 60) % 24, minutes % 60)
    }

    func isOpen(at date: Date) -> Bool {
        guard !alwaysOn else { return true }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let weekday = cal.component(.weekday, from: date)
        if weekdaysOnly && (weekday == 1 || weekday == 7) { return false }
        let minutes = cal.component(.hour, from: date) * 60 + cal.component(.minute, from: date)
        if closeMinute > openMinute {
            return minutes >= openMinute && minutes < closeMinute
        }
        return minutes >= openMinute || minutes < closeMinute
    }

    /// The next open or close, whichever comes first.
    func nextEvent(after date: Date) -> (opening: Bool, at: Date)? {
        guard !alwaysOn else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let today = cal.startOfDay(for: date)
        var best: (Date, Bool)?

        for offset in 0...8 {
            guard let day = cal.date(byAdding: .day, value: offset, to: today) else { continue }
            if weekdaysOnly {
                let weekday = cal.component(.weekday, from: day)
                if weekday == 1 || weekday == 7 { continue }
            }
            guard let open = cal.date(bySettingHour: openMinute / 60, minute: openMinute % 60, second: 0, of: day),
                  let close = cal.date(bySettingHour: closeMinute / 60, minute: closeMinute % 60, second: 0, of: day)
            else { continue }

            if open > date, best == nil || open < best!.0 { best = (open, true) }
            if close > date, best == nil || close < best!.0 { best = (close, false) }
        }
        guard let found = best else { return nil }
        return (found.1, found.0)
    }

    func localTimeText(at date: Date) -> String {
        let f = DateFormatter()
        f.timeZone = zone
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }
}

struct SessionOverlap: Identifiable {
    var a: String
    var b: String
    var start: Date
    var end: Date

    var id: String { a + b + String(start.timeIntervalSince1970) }
    var minutes: Int { Int(end.timeIntervalSince(start) / 60) }
}

enum MarketCatalog {
    static let all: [MarketSession] = [
        MarketSession(id: "tse", name: "Tokyo", short: "TSE", zoneID: "Asia/Tokyo",
                      openMinute: 9 * 60, closeMinute: 15 * 60, weekdaysOnly: true),
        MarketSession(id: "hkex", name: "Hong Kong", short: "HKEX", zoneID: "Asia/Hong_Kong",
                      openMinute: 9 * 60 + 30, closeMinute: 16 * 60, weekdaysOnly: true),
        MarketSession(id: "sgx", name: "Singapore", short: "SGX", zoneID: "Asia/Singapore",
                      openMinute: 9 * 60, closeMinute: 17 * 60, weekdaysOnly: true),
        MarketSession(id: "lse", name: "London", short: "LSE", zoneID: "Europe/London",
                      openMinute: 8 * 60, closeMinute: 16 * 60 + 30, weekdaysOnly: true),
        MarketSession(id: "xetra", name: "Frankfurt", short: "XETRA", zoneID: "Europe/Berlin",
                      openMinute: 9 * 60, closeMinute: 17 * 60 + 30, weekdaysOnly: true),
        MarketSession(id: "nyse", name: "New York", short: "NYSE", zoneID: "America/New_York",
                      openMinute: 9 * 60 + 30, closeMinute: 16 * 60, weekdaysOnly: true),
        MarketSession(id: "btc", name: "Bitcoin (never closes)", short: "BTC", zoneID: "UTC",
                      openMinute: 0, closeMinute: 0, weekdaysOnly: false)
    ]

    static func session(id: String) -> MarketSession? {
        all.first { $0.id == id }
    }

    /// Windows where two sessions are open at once, scanned on a 5-minute grid
    /// in the user's own timezone. Longest first, minimum half an hour.
    static func overlaps(_ sessions: [MarketSession], on day: Date, zone: TimeZone) -> [SessionOverlap] {
        guard sessions.count > 1 else { return [] }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let start = cal.startOfDay(for: day)
        guard let end = cal.date(byAdding: .day, value: 1, to: start) else { return [] }

        var results: [SessionOverlap] = []
        for i in 0..<(sessions.count - 1) {
            for j in (i + 1)..<sessions.count {
                let a = sessions[i]
                let b = sessions[j]
                var runStart: Date?
                var cursor = start
                while cursor < end {
                    let both = a.isOpen(at: cursor) && b.isOpen(at: cursor)
                    if both {
                        if runStart == nil { runStart = cursor }
                    } else if let open = runStart {
                        if cursor.timeIntervalSince(open) >= 1800 {
                            results.append(SessionOverlap(a: a.short, b: b.short, start: open, end: cursor))
                        }
                        runStart = nil
                    }
                    cursor = cursor.addingTimeInterval(300)
                }
                if let open = runStart, end.timeIntervalSince(open) >= 1800 {
                    results.append(SessionOverlap(a: a.short, b: b.short, start: open, end: end))
                }
            }
        }
        return results.sorted { $0.minutes > $1.minutes }
    }
}
