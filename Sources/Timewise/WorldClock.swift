import Foundation

/// A city the user picked to watch. `id` is the IANA identifier, so it stays
/// valid across saves and daylight-saving changes.
struct WorldCity: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var region: String
    var code: String
    var inMenuBar: Bool
    /// Decimal degrees, parsed from the system zone table. Zero means unknown.
    var latitude: Double = 0
    var longitude: Double = 0
}

extension WorldCity {
    private enum CodingKeys: String, CodingKey {
        case id, name, region, code, inMenuBar, latitude, longitude
    }

    /// Tolerant decoding so a city saved before coordinates existed still loads.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let identifier = (try? c.decode(String.self, forKey: .id)) ?? "UTC"
        let cityName = (try? c.decode(String.self, forKey: .name)) ?? "City"
        let area = (try? c.decode(String.self, forKey: .region)) ?? ""
        let short = (try? c.decode(String.self, forKey: .code)) ?? "CIT"
        let pinned = (try? c.decode(Bool.self, forKey: .inMenuBar)) ?? false
        let lat = (try? c.decode(Double.self, forKey: .latitude)) ?? 0
        let lon = (try? c.decode(Double.self, forKey: .longitude)) ?? 0
        self.init(id: identifier, name: cityName, region: area, code: short,
                  inMenuBar: pinned, latitude: lat, longitude: lon)
    }
}

extension WorldCity {
    var timeZone: TimeZone { TimeZone(identifier: id) ?? .current }

    private func formatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.timeZone = timeZone
        f.dateFormat = format
        return f
    }

    func timeText(at date: Date) -> String {
        formatter("HH:mm").string(from: date)
    }

    /// Whole-hour difference from the machine's own zone, e.g. "+8h", "−2h 30m".
    func offsetText(at date: Date) -> String {
        let here = TimeZone.current.secondsFromGMT(for: date)
        let there = timeZone.secondsFromGMT(for: date)
        let diff = there - here
        if diff == 0 { return "same time" }
        let sign = diff > 0 ? "+" : "−"
        let total = abs(diff) / 60
        let hours = total / 60
        let minutes = total % 60
        if minutes == 0 { return "\(sign)\(hours)h" }
        if hours == 0 { return "\(sign)\(minutes)m" }
        return "\(sign)\(hours)h \(minutes)m"
    }

    /// Which calendar day it already is there, relative to here.
    func dayText(at date: Date) -> String {
        var here = Calendar.current
        here.timeZone = .current
        var there = Calendar.current
        there.timeZone = timeZone
        let a = here.startOfDay(for: date)
        let b = there.startOfDay(for: date)
        let days = Int((b.timeIntervalSince(a) / 86400).rounded())
        switch days {
        case 1: return "Tomorrow"
        case -1: return "Yesterday"
        default: return "Today"
        }
    }

    func isDaytime(at date: Date) -> Bool {
        var calendar = Calendar.current
        calendar.timeZone = timeZone
        let hour = calendar.component(.hour, from: date)
        return hour >= 6 && hour < 18
    }

    func daySymbol(at date: Date) -> String {
        isDaytime(at: date) ? "sun.max.fill" : "moon.stars.fill"
    }
}

/// Every IANA zone macOS knows about, read from the system's own zone table so
/// the list cannot go stale (new zones appear with OS updates).
enum WorldCatalog {
    static let all: [WorldCity] = build()

    static func matches(_ query: String) -> [WorldCity] {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !needle.isEmpty else { return [] }
        return all.filter { city in
            city.name.lowercased().contains(needle)
                || city.region.lowercased().contains(needle)
                || city.code.lowercased() == needle
                || city.id.lowercased().contains(needle)
        }
    }

    private static func build() -> [WorldCity] {
        var cities: [WorldCity] = []
        for path in ["/usr/share/zoneinfo/zone.tab", "/var/db/timezone/zoneinfo/zone.tab"] {
            guard let contents = try? String(contentsOfFile: path, encoding: .utf8), !contents.isEmpty else { continue }
            for line in contents.split(separator: "\n") {
                guard !line.hasPrefix("#") else { continue }
                let fields = line.split(separator: "\t")
                guard fields.count >= 3 else { continue }
                let country = String(fields[0])
                let identifier = String(fields[2]).trimmingCharacters(in: .whitespaces)
                guard identifier.contains("/") else { continue }
                let cityPart = identifier.split(separator: "/").last.map(String.init) ?? identifier
                let city = cityPart.replacingOccurrences(of: "_", with: " ")
                let region = Locale.current.localizedString(forRegionCode: country) ?? country
                let point = coordinates(String(fields[1]))
                cities.append(WorldCity(
                    id: identifier,
                    name: city,
                    region: region,
                    code: shortCode(for: city),
                    inMenuBar: false,
                    latitude: point?.0 ?? 0,
                    longitude: point?.1 ?? 0
                ))
            }
            if !cities.isEmpty { break }
        }

        // zone.tab is the only place with country codes, but it is not on every
        // install — Foundation's own list fills any gaps so search never comes
        // up empty.
        var covered = Set(cities.map { $0.id })
        for identifier in TimeZone.knownTimeZoneIdentifiers where !covered.contains(identifier) {
            let cityPart = identifier.split(separator: "/").last.map(String.init) ?? identifier
            let city = cityPart.replacingOccurrences(of: "_", with: " ")
            let point = knownCoordinates[identifier] ?? (0, 0)
            cities.append(WorldCity(
                id: identifier,
                name: city,
                region: "",
                code: shortCode(for: city),
                inMenuBar: false,
                latitude: point.0,
                longitude: point.1
            ))
            covered.insert(identifier)
        }

        if cities.isEmpty {
            cities = fallback
        }
        var seen = Set<String>()
        let unique = cities.filter { seen.insert($0.id).inserted }
        return unique.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// zone.tab writes coordinates as ±DDMM±DDDMM (or with seconds). Prayer
    /// times need decimal degrees, so parse it here rather than shipping a
    /// second table of coordinates that can drift.
    private static func coordinates(_ raw: String) -> (Double, Double)? {
        let chars = Array(raw.trimmingCharacters(in: .whitespaces))
        guard chars.count >= 9, chars[0] == "+" || chars[0] == "-" else { return nil }
        var split = 1
        while split < chars.count, chars[split] != "+", chars[split] != "-" { split += 1 }
        guard split < chars.count else { return nil }

        func parse(_ slice: ArraySlice<Character>, degreeDigits: Int) -> Double? {
            guard let sign = slice.first, sign == "+" || sign == "-" else { return nil }
            let digits = Array(slice.dropFirst()).filter { $0.isNumber }
            guard digits.count >= degreeDigits + 2 else { return nil }
            let degrees = Double(String(digits.prefix(degreeDigits))) ?? 0
            let minutes = Double(String(digits.dropFirst(degreeDigits).prefix(2))) ?? 0
            let seconds = Double(String(digits.dropFirst(degreeDigits + 2))) ?? 0
            let value = degrees + minutes / 60 + seconds / 3600
            return sign == "-" ? -value : value
        }

        guard let lat = parse(chars[0..<split], degreeDigits: 2),
              let lon = parse(chars[split..<chars.count], degreeDigits: 3) else { return nil }
        return (lat, lon)
    }

    /// Coordinates for zones that the system table did not cover, so prayer
    /// times still work if the build machine lacks zone.tab.
    private static let knownCoordinates: [String: (Double, Double)] = [
        "Asia/Kuala_Lumpur": (3.1390, 101.6869),
        "Asia/Singapore": (1.3521, 103.8198),
        "Asia/Tokyo": (35.6762, 139.6503),
        "Asia/Hong_Kong": (22.3193, 114.1694),
        "Asia/Shanghai": (31.2304, 121.4737),
        "Europe/London": (51.5074, -0.1278),
        "Europe/Paris": (48.8566, 2.3522),
        "America/New_York": (40.7128, -74.0060),
        "America/Los_Angeles": (34.0522, -118.2437),
        "Australia/Sydney": (-33.8688, 151.2093),
        "Asia/Dubai": (25.2048, 55.2708),
        "Asia/Kolkata": (22.5726, 88.3639)
    ]

    /// Airport-style codes for places people actually put in a menu bar;
    /// everything else gets a readable 3-letter abbreviation.
    private static func shortCode(for city: String) -> String {
        let key = city.lowercased()
        if let code = knownCodes[key] { return code }
        let letters = city.uppercased().filter { $0.isLetter }
        return String(letters.prefix(3))
    }

    private static let knownCodes: [String: String] = [
        "kuala lumpur": "KUL", "singapore": "SIN", "tokyo": "TYO", "osaka": "OSA",
        "london": "LON", "new york": "NYC", "los angeles": "LAX", "san francisco": "SFO",
        "chicago": "CHI", "toronto": "YYZ", "vancouver": "YVR", "sydney": "SYD",
        "melbourne": "MEL", "brisbane": "BNE", "perth": "PER", "adelaide": "ADL",
        "auckland": "AKL", "wellington": "WLG", "hong kong": "HKG", "shanghai": "SHA",
        "beijing": "BJS", "taipei": "TPE", "seoul": "SEL", "bangkok": "BKK",
        "jakarta": "JKT", "manila": "MNL", "ho chi minh": "SGN", "hanoi": "HAN",
        "phnom penh": "PNH", "yangon": "RGN", "dubai": "DXB", "doha": "DOH",
        "riyadh": "RUH", "istanbul": "IST", "moscow": "MOW", "berlin": "BER",
        "paris": "PAR", "amsterdam": "AMS", "brussels": "BRU", "zurich": "ZRH",
        "geneva": "GVA", "madrid": "MAD", "barcelona": "BCN", "lisbon": "LIS",
        "rome": "ROM", "milan": "MIL", "vienna": "VIE", "prague": "PRG",
        "warsaw": "WAW", "stockholm": "STO", "oslo": "OSL", "copenhagen": "CPH",
        "helsinki": "HEL", "dublin": "DUB", "reykjavik": "REK", "cairo": "CAI",
        "nairobi": "NBO", "lagos": "LOS", "johannesburg": "JNB", "cape town": "CPT",
        "sao paulo": "SAO", "rio de janeiro": "RIO", "buenos aires": "BUE",
        "santiago": "SCL", "lima": "LIM", "bogota": "BOG", "mexico city": "MEX",
        "honolulu": "HNL", "anchorage": "ANC", "denver": "DEN", "seattle": "SEA",
        "boston": "BOS", "washington": "WAS", "miami": "MIA", "dallas": "DFW",
        "houston": "HOU", "phoenix": "PHX", "montreal": "YMQ", "ottawa": "YOW",
        "calgary": "YYC", "delhi": "DEL", "mumbai": "BOM", "kolkata": "CCU",
        "bangalore": "BLR", "chennai": "MAA", "hyderabad": "HYD", "dhaka": "DAC",
        "karachi": "KHI", "lahore": "LHE", "islamabad": "ISB", "colombo": "CMB",
        "kathmandu": "KTM", "male": "MLE", "suva": "SUV", "port moresby": "POM"
    ]

    /// Used only if the system zone table cannot be read.
    private static let fallback: [WorldCity] = [
        WorldCity(id: "Asia/Kuala_Lumpur", name: "Kuala Lumpur", region: "Malaysia", code: "KUL", inMenuBar: false, latitude: 3.1390, longitude: 101.6869),
        WorldCity(id: "Asia/Singapore", name: "Singapore", region: "Singapore", code: "SIN", inMenuBar: false, latitude: 1.3521, longitude: 103.8198),
        WorldCity(id: "Asia/Tokyo", name: "Tokyo", region: "Japan", code: "TYO", inMenuBar: false, latitude: 35.6762, longitude: 139.6503),
        WorldCity(id: "Asia/Hong_Kong", name: "Hong Kong", region: "Hong Kong", code: "HKG", inMenuBar: false, latitude: 22.3193, longitude: 114.1694),
        WorldCity(id: "Asia/Shanghai", name: "Shanghai", region: "China", code: "SHA", inMenuBar: false, latitude: 31.2304, longitude: 121.4737),
        WorldCity(id: "Europe/London", name: "London", region: "United Kingdom", code: "LON", inMenuBar: false, latitude: 51.5074, longitude: -0.1278),
        WorldCity(id: "Europe/Paris", name: "Paris", region: "France", code: "PAR", inMenuBar: false, latitude: 48.8566, longitude: 2.3522),
        WorldCity(id: "America/New_York", name: "New York", region: "United States", code: "NYC", inMenuBar: false, latitude: 40.7128, longitude: -74.0060),
        WorldCity(id: "America/Los_Angeles", name: "Los Angeles", region: "United States", code: "LAX", inMenuBar: false, latitude: 34.0522, longitude: -118.2437),
        WorldCity(id: "Australia/Sydney", name: "Sydney", region: "Australia", code: "SYD", inMenuBar: false, latitude: -33.8688, longitude: 151.2093),
        WorldCity(id: "Asia/Dubai", name: "Dubai", region: "United Arab Emirates", code: "DXB", inMenuBar: false, latitude: 25.2048, longitude: 55.2708),
        WorldCity(id: "Asia/Kolkata", name: "Kolkata", region: "India", code: "CCU", inMenuBar: false, latitude: 22.5726, longitude: 88.3639)
    ]
}
