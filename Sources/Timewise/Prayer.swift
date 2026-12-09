import Foundation

/// Which convention the angles come from. Malaysian default is JAKIM.
enum PrayerMethod: String, CaseIterable, Identifiable {
    case jakim
    case mwl
    case isna
    case egypt
    case karachi
    case ummAlQura

    var id: String { rawValue }

    var title: String {
        switch self {
        case .jakim: return "JAKIM (Malaysia)"
        case .mwl: return "Muslim World League"
        case .isna: return "ISNA (North America)"
        case .egypt: return "Egyptian Authority"
        case .karachi: return "University of Karachi"
        case .ummAlQura: return "Umm al-Qura (Makkah)"
        }
    }

    /// Degrees below the horizon for Fajr.
    var fajrAngle: Double {
        switch self {
        case .jakim: return 20
        case .mwl: return 18
        case .isna: return 15
        case .egypt: return 19.5
        case .karachi: return 18
        case .ummAlQura: return 18.5
        }
    }

    /// Degrees for Isha; nil means "a fixed gap after Maghrib".
    var ishaAngle: Double? {
        switch self {
        case .jakim: return 18
        case .mwl: return 17
        case .isna: return 15
        case .egypt: return 17.5
        case .karachi: return 18
        case .ummAlQura: return nil
        }
    }

    var ishaIntervalMinutes: Int { self == .ummAlQura ? 90 : 0 }
}

struct PrayerTime: Identifiable {
    var name: String
    var date: Date
    var isPrayer: Bool

    var id: String { name }
}

struct PrayerDay {
    var fajr: Date
    var sunrise: Date
    var dhuhr: Date
    var asr: Date
    var maghrib: Date
    var isha: Date

    /// The five prayers plus sunrise as a marker, in order.
    var all: [PrayerTime] {
        [
            PrayerTime(name: "Subuh", date: fajr, isPrayer: true),
            PrayerTime(name: "Syuruk", date: sunrise, isPrayer: false),
            PrayerTime(name: "Zohor", date: dhuhr, isPrayer: true),
            PrayerTime(name: "Asar", date: asr, isPrayer: true),
            PrayerTime(name: "Maghrib", date: maghrib, isPrayer: true),
            PrayerTime(name: "Isyak", date: isha, isPrayer: true)
        ]
    }

    func next(after now: Date) -> PrayerTime? {
        all.filter { $0.date > now }.min { $0.date < $1.date }
    }
}

/// Solar position arithmetic — the same equations every prayer-time table uses,
/// evaluated locally so it works offline and needs no API key.
enum PrayerCalculator {
    static func times(date: Date,
                      latitude: Double,
                      longitude: Double,
                      zone: TimeZone,
                      method: PrayerMethod,
                      asrHanafi: Bool) -> PrayerDay? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let comps = cal.dateComponents([.year, .month, .day], from: date)
        guard let year = comps.year, let month = comps.month, let day = comps.day else { return nil }

        let jd = julianDay(year: year, month: month, day: day)
        let sun = sunPosition(jd: jd)
        let decl = sun.declination
        // Solar noon in hours UTC for this date at this longitude.
        let noonUTC = 12.0 - sun.equationOfTime - longitude / 15.0

        func hours(_ angle: Double, forward: Bool) -> Double? {
            guard let offset = hourAngle(altitude: angle, latitude: latitude, declination: decl) else { return nil }
            return forward ? noonUTC + offset : noonUTC - offset
        }

        guard let fajrH = hours(-method.fajrAngle, forward: false),
              let sunriseH = hours(-0.833, forward: false),
              let maghribH = hours(-0.833, forward: true) else { return nil }

        let shadow = asrHanafi ? 2.0 : 1.0
        let asrAltitude = atan(1.0 / (shadow + tan(rad(abs(latitude - decl))))) * 180 / .pi
        guard let asrH = hours(asrAltitude, forward: true) else { return nil }

        let dhuhrH = noonUTC + 2.0 / 60.0
        let ishaH: Double
        if let angle = method.ishaAngle {
            guard let value = hours(-angle, forward: true) else { return nil }
            ishaH = value
        } else {
            ishaH = maghribH + Double(method.ishaIntervalMinutes) / 60.0
        }

        guard let midnightUTC = utcMidnight(year: year, month: month, day: day) else { return nil }
        func inst(_ hourValue: Double) -> Date {
            midnightUTC.addingTimeInterval(hourValue * 3600)
        }

        return PrayerDay(fajr: inst(fajrH),
                         sunrise: inst(sunriseH),
                         dhuhr: inst(dhuhrH),
                         asr: inst(asrH),
                         maghrib: inst(maghribH),
                         isha: inst(ishaH))
    }

    // MARK: - Astronomy

    static func julianDay(year: Int, month: Int, day: Int) -> Double {
        var y = year
        var m = month
        if m <= 2 {
            y -= 1
            m += 12
        }
        let a = floor(Double(y) / 100.0)
        let b = 2 - a + floor(a / 4.0)
        return floor(365.25 * Double(y + 4716)) + floor(30.6001 * Double(m + 1)) + Double(day) + b - 1524.5
    }

    static func sunPosition(jd: Double) -> (declination: Double, equationOfTime: Double) {
        let d = jd - 2451545.0
        let g = fixAngle(357.529 + 0.98560028 * d)
        let q = fixAngle(280.459 + 0.98564736 * d)
        let l = fixAngle(q + 1.915 * sin(rad(g)) + 0.020 * sin(rad(2 * g)))
        let e = 23.439 - 0.00000036 * d
        let ra = fixHour(atan2(cos(rad(e)) * sin(rad(l)), cos(rad(l))) * 180 / .pi / 15)
        let declination = asin(sin(rad(e)) * sin(rad(l))) * 180 / .pi
        let equationOfTime = q / 15 - ra
        return (declination, equationOfTime)
    }

    /// Hours between solar noon and the moment the sun sits at `altitude`.
    /// Altitude is signed: negative below the horizon (Fajr 20° → -20).
    static func hourAngle(altitude: Double, latitude: Double, declination: Double) -> Double? {
        let numerator = sin(rad(altitude)) - sin(rad(latitude)) * sin(rad(declination))
        let denominator = cos(rad(latitude)) * cos(rad(declination))
        guard abs(denominator) > 0.000001 else { return nil }
        let ratio = numerator / denominator
        guard ratio >= -1, ratio <= 1 else { return nil }
        return acos(ratio) * 180 / .pi / 15
    }

    private static func utcMidnight(year: Int, month: Int, day: Int) -> Date? {
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = 0
        comps.minute = 0
        comps.second = 0
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC") ?? .current
        return utc.date(from: comps)
    }

    private static func rad(_ degrees: Double) -> Double { degrees * .pi / 180 }

    private static func fixAngle(_ value: Double) -> Double {
        var v = value.truncatingRemainder(dividingBy: 360)
        if v < 0 { v += 360 }
        return v
    }

    private static func fixHour(_ value: Double) -> Double {
        var v = value.truncatingRemainder(dividingBy: 24)
        if v < 0 { v += 24 }
        return v
    }
}
