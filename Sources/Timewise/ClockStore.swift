import AppKit
import Foundation
import SwiftUI

final class ClockStore: ObservableObject {
    static let shared = ClockStore()

    @Published var groups: [AlarmGroup] = [] { didSet { scheduleSave() } }
    @Published var looseAlarms: [Alarm] = [] { didSet { scheduleSave() } }
    @Published var timers: [CountdownTimer] = [] { didSet { scheduleSave() } }
    @Published var timerHistory: [TimerHistoryItem] = [] { didSet { scheduleSave() } }
    @Published var now = Date()
    @Published var flash: FlashItem?
    @Published var snoozes: [Snooze] = [] { didSet { scheduleSave() } }
    @Published var missed: MissedSummary?

    // Preferences
    @Published var menuBarVisible = true { didSet { scheduleSave(); StatusBarController.shared.applyVisibility() } }
    @Published var showTime = true { didSet { scheduleSave() } }
    @Published var showName = true { didSet { scheduleSave() } }
    @Published var showCountdown = true { didSet { scheduleSave() } }
    @Published var talkingInterval = 0 { didSet { scheduleSave() } }    // minutes, 0 = off
    @Published var speakAlarmName = true { didSet { scheduleSave() } }
    @Published var showDesktopPanel = false { didSet { scheduleSave(); DesktopPanelController.shared.applyVisibility() } }
    @Published var worldCities: [WorldCity] = [] { didSet { scheduleSave() } }
    @Published var countdowns: [CountdownItem] = [] { didSet { scheduleSave() } }
    @Published var sessions: [MarketSession] = [] { didSet { scheduleSave() } }
    @Published var showSessionsInMenuBar = false { didSet { scheduleSave() } }
    @Published var showSessionCountdown = true { didSet { scheduleSave() } }
    @Published var showAlarmSegment = true { didSet { scheduleSave() } }
    @Published var showCountdownsInMenuBar = true { didSet { scheduleSave() } }
    @Published var showPrayerCountdown = true { didSet { scheduleSave() } }
    @Published var menuBarFontSize = 11 { didSet { scheduleSave(); StatusBarController.shared.refreshTitle() } }
    @Published var prayerEnabled = false { didSet { scheduleSave() } }
    @Published var prayerChime = true { didSet { scheduleSave() } }
    @Published var prayerInMenuBar = false { didSet { scheduleSave() } }
    @Published var prayerCityName = "Kuala Lumpur" { didSet { scheduleSave() } }
    @Published var prayerLatitude = 3.1390 { didSet { scheduleSave() } }
    @Published var prayerLongitude = 101.6869 { didSet { scheduleSave() } }
    @Published var prayerZoneID = "Asia/Kuala_Lumpur" { didSet { scheduleSave() } }
    @Published var prayerMethod = "jakim" { didSet { scheduleSave() } }
    @Published var prayerAsrHanafi = false { didSet { scheduleSave() } }
    @Published var showDayNight = true { didSet { scheduleSave() } }
    @Published var showCitiesInMenuBar = true { didSet { scheduleSave() } }
    @Published var speechSpeed = "normal" { didSet { scheduleSave(); Speaker.shared.rate = ClockStore.rateValue(speechSpeed) } }
    @Published var nagEnabled = false { didSet { scheduleSave() } }
    @Published var snoozeMinutes = 9 { didSet { scheduleSave() } }
    @Published var showWeekNumber = false { didSet { scheduleSave() } }
    @Published var showDayProgress = false { didSet { scheduleSave() } }

    static func rateValue(_ name: String) -> Float {
        switch name {
        case "slow": return 0.40
        case "fast": return 0.58
        default: return 0.50
        }
    }

    private var ticker: Timer?
    private var saveWork: DispatchWorkItem?
    private var loaded = false
    private var lastSpokenKey = ""
    /// Last time the one-second tick ran. A gap means the Mac slept or the app
    /// was closed, which is exactly when alarms can be missed.
    private var lastSweep = Date()
    private var lastSweepSave = Date()
    private var lastNagAt: Date?
    private var lastPrayerKey = ""

    private struct Snapshot: Codable {
        var groups: [AlarmGroup] = []
        var looseAlarms: [Alarm] = []
        var timers: [CountdownTimer] = []
        var timerHistory: [TimerHistoryItem] = []
        var menuBarVisible = true
        var showTime = true
        var showName = true
        var showCountdown = true
        var talkingInterval = 0
        var speakAlarmName = true
        var speechSpeed = "normal"
        var showDayNight = true
        var showCitiesInMenuBar = true
        var worldCities: [WorldCity] = []
        var showDesktopPanel = false
        var countdowns: [CountdownItem] = []
        var sessions: [MarketSession] = []
        var showSessionsInMenuBar = false
        var showSessionCountdown = true
        var showAlarmSegment = true
        var showCountdownsInMenuBar = true
        var showPrayerCountdown = true
        var menuBarFontSize = 11
        var prayerEnabled = false
        var prayerChime = true
        var prayerInMenuBar = false
        var prayerCityName = "Kuala Lumpur"
        var prayerLatitude = 3.1390
        var prayerLongitude = 101.6869
        var prayerZoneID = "Asia/Kuala_Lumpur"
        var prayerMethod = "jakim"
        var prayerAsrHanafi = false
        var snoozes: [Snooze] = []
        var nagEnabled = false
        var snoozeMinutes = 9
        var showWeekNumber = false
        var showDayProgress = false
        var lastSweep: Date?

        init() {}

        /// Tolerant decoding: a state file written by an older build must not be
        /// rejected because a new key is absent — that would silently wipe the
        /// user's alarms on upgrade.
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            groups = (try? c.decode([AlarmGroup].self, forKey: .groups)) ?? []
            looseAlarms = (try? c.decode([Alarm].self, forKey: .looseAlarms)) ?? []
            timers = (try? c.decode([CountdownTimer].self, forKey: .timers)) ?? []
            timerHistory = (try? c.decode([TimerHistoryItem].self, forKey: .timerHistory)) ?? []
            menuBarVisible = (try? c.decode(Bool.self, forKey: .menuBarVisible)) ?? true
            showName = (try? c.decode(Bool.self, forKey: .showName)) ?? true
            showTime = (try? c.decode(Bool.self, forKey: .showTime)) ?? true
            showCountdown = (try? c.decode(Bool.self, forKey: .showCountdown)) ?? true
            talkingInterval = (try? c.decode(Int.self, forKey: .talkingInterval)) ?? 0
            speakAlarmName = (try? c.decode(Bool.self, forKey: .speakAlarmName)) ?? true
            speechSpeed = (try? c.decode(String.self, forKey: .speechSpeed)) ?? "normal"
            showDayNight = (try? c.decode(Bool.self, forKey: .showDayNight)) ?? true
            showCitiesInMenuBar = (try? c.decode(Bool.self, forKey: .showCitiesInMenuBar)) ?? true
            worldCities = (try? c.decode([WorldCity].self, forKey: .worldCities)) ?? []
            countdowns = (try? c.decode([CountdownItem].self, forKey: .countdowns)) ?? []
            sessions = (try? c.decode([MarketSession].self, forKey: .sessions)) ?? []
            showSessionsInMenuBar = (try? c.decode(Bool.self, forKey: .showSessionsInMenuBar)) ?? false
            showSessionCountdown = (try? c.decode(Bool.self, forKey: .showSessionCountdown)) ?? true
            showAlarmSegment = (try? c.decode(Bool.self, forKey: .showAlarmSegment)) ?? true
            showCountdownsInMenuBar = (try? c.decode(Bool.self, forKey: .showCountdownsInMenuBar)) ?? true
            showPrayerCountdown = (try? c.decode(Bool.self, forKey: .showPrayerCountdown)) ?? true
            menuBarFontSize = (try? c.decode(Int.self, forKey: .menuBarFontSize)) ?? 11
            prayerEnabled = (try? c.decode(Bool.self, forKey: .prayerEnabled)) ?? false
            prayerChime = (try? c.decode(Bool.self, forKey: .prayerChime)) ?? true
            prayerInMenuBar = (try? c.decode(Bool.self, forKey: .prayerInMenuBar)) ?? false
            prayerCityName = (try? c.decode(String.self, forKey: .prayerCityName)) ?? "Kuala Lumpur"
            prayerLatitude = (try? c.decode(Double.self, forKey: .prayerLatitude)) ?? 3.1390
            prayerLongitude = (try? c.decode(Double.self, forKey: .prayerLongitude)) ?? 101.6869
            prayerZoneID = (try? c.decode(String.self, forKey: .prayerZoneID)) ?? "Asia/Kuala_Lumpur"
            prayerMethod = (try? c.decode(String.self, forKey: .prayerMethod)) ?? "jakim"
            prayerAsrHanafi = (try? c.decode(Bool.self, forKey: .prayerAsrHanafi)) ?? false
            showDesktopPanel = (try? c.decode(Bool.self, forKey: .showDesktopPanel)) ?? false
            snoozes = (try? c.decode([Snooze].self, forKey: .snoozes)) ?? []
            nagEnabled = (try? c.decode(Bool.self, forKey: .nagEnabled)) ?? false
            snoozeMinutes = (try? c.decode(Int.self, forKey: .snoozeMinutes)) ?? 9
            showWeekNumber = (try? c.decode(Bool.self, forKey: .showWeekNumber)) ?? false
            showDayProgress = (try? c.decode(Bool.self, forKey: .showDayProgress)) ?? false
            lastSweep = try? c.decode(Date.self, forKey: .lastSweep)
        }
    }

    // MARK: - Lifecycle

    func start() {
        load()
        loaded = true
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(t, forMode: .common)
        ticker = t
        tick()
    }

    func tick() {
        let date = Date()
        now = date
        fireDueAlarms(date)
        fireDueTimers(date)
        fireDueSnoozes(date)
        nagIfNeeded(date)
        tickPrayer(date)
        sweepMissed(date)
        tickTalkingClock(date)
        if let f = flash, f.until <= date { flash = nil }
        // Keep the sweep timestamp fresh on disk, otherwise a relaunch reports
        // alarms that were actually handled hours ago.
        if date.timeIntervalSince(lastSweepSave) >= 60 {
            lastSweepSave = date
            saveNow()
        }
    }

    // MARK: - Persistence

    private var stateURL: URL? {
        let fm = FileManager.default
        guard let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        let dir = base.appendingPathComponent("Timewise", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true, attributes: nil)
        return dir.appendingPathComponent("state.json")
    }

    private func load() {
        guard let url = stateURL, let data = try? Data(contentsOf: url) else { return }
        guard let snap = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        groups = snap.groups
        looseAlarms = snap.looseAlarms
        timers = snap.timers
        timerHistory = snap.timerHistory
        menuBarVisible = snap.menuBarVisible
        showName = snap.showName
        showTime = snap.showTime
        showCountdown = snap.showCountdown
        talkingInterval = snap.talkingInterval
        speakAlarmName = snap.speakAlarmName
        speechSpeed = snap.speechSpeed
        showDayNight = snap.showDayNight
        showCitiesInMenuBar = snap.showCitiesInMenuBar
        worldCities = snap.worldCities
        countdowns = snap.countdowns
        sessions = snap.sessions
        showSessionsInMenuBar = snap.showSessionsInMenuBar
        showSessionCountdown = snap.showSessionCountdown
        showAlarmSegment = snap.showAlarmSegment
        showCountdownsInMenuBar = snap.showCountdownsInMenuBar
        showPrayerCountdown = snap.showPrayerCountdown
        menuBarFontSize = snap.menuBarFontSize
        prayerEnabled = snap.prayerEnabled
        prayerChime = snap.prayerChime
        prayerInMenuBar = snap.prayerInMenuBar
        prayerCityName = snap.prayerCityName
        prayerLatitude = snap.prayerLatitude
        prayerLongitude = snap.prayerLongitude
        prayerZoneID = snap.prayerZoneID
        prayerMethod = snap.prayerMethod
        prayerAsrHanafi = snap.prayerAsrHanafi
        showDesktopPanel = snap.showDesktopPanel
        snoozes = snap.snoozes
        nagEnabled = snap.nagEnabled
        snoozeMinutes = snap.snoozeMinutes
        showWeekNumber = snap.showWeekNumber
        showDayProgress = snap.showDayProgress
        // Resume the gap check from the moment the app was last alive, so a
        // relaunch after a missed alarm still reports it.
        if let last = snap.lastSweep, last < Date().addingTimeInterval(-120) {
            lastSweep = last
        }
        Speaker.shared.rate = ClockStore.rateValue(speechSpeed)
    }

    private func scheduleSave() {
        guard loaded else { return }
        saveWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.saveNow() }
        saveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
    }

    func saveNow() {
        guard let url = stateURL else { return }
        var snap = Snapshot()
        snap.groups = groups
        snap.looseAlarms = looseAlarms
        snap.timers = timers
        snap.timerHistory = timerHistory
        snap.menuBarVisible = menuBarVisible
        snap.showName = showName
        snap.showTime = showTime
        snap.showCountdown = showCountdown
        snap.talkingInterval = talkingInterval
        snap.speakAlarmName = speakAlarmName
        snap.speechSpeed = speechSpeed
        snap.showDayNight = showDayNight
        snap.showCitiesInMenuBar = showCitiesInMenuBar
        snap.worldCities = worldCities
        snap.countdowns = countdowns
        snap.sessions = sessions
        snap.showSessionsInMenuBar = showSessionsInMenuBar
        snap.showSessionCountdown = showSessionCountdown
        snap.showAlarmSegment = showAlarmSegment
        snap.showCountdownsInMenuBar = showCountdownsInMenuBar
        snap.showPrayerCountdown = showPrayerCountdown
        snap.menuBarFontSize = menuBarFontSize
        snap.prayerEnabled = prayerEnabled
        snap.prayerChime = prayerChime
        snap.prayerInMenuBar = prayerInMenuBar
        snap.prayerCityName = prayerCityName
        snap.prayerLatitude = prayerLatitude
        snap.prayerLongitude = prayerLongitude
        snap.prayerZoneID = prayerZoneID
        snap.prayerMethod = prayerMethod
        snap.prayerAsrHanafi = prayerAsrHanafi
        snap.showDesktopPanel = showDesktopPanel
        snap.snoozes = snoozes
        snap.nagEnabled = nagEnabled
        snap.snoozeMinutes = snoozeMinutes
        snap.showWeekNumber = showWeekNumber
        snap.showDayProgress = showDayProgress
        snap.lastSweep = lastSweep
        if let data = try? JSONEncoder().encode(snap) {
            try? data.write(to: url, options: .atomic)
        }
    }

    // MARK: - Groups and alarms

    func group(_ id: UUID) -> AlarmGroup? {
        groups.first { $0.id == id }
    }

    func alarm(_ id: UUID) -> Alarm? {
        for g in groups {
            if let a = g.alarms.first(where: { $0.id == id }) { return a }
        }
        return looseAlarms.first { $0.id == id }
    }

    func groupOwning(_ alarmID: UUID) -> UUID? {
        for g in groups {
            if g.alarms.contains(where: { $0.id == alarmID }) { return g.id }
        }
        return nil
    }

    var enabledAlarmCount: Int {
        let inGroups = groups.filter { $0.enabled }.reduce(0) { $0 + $1.alarms.filter { $0.enabled }.count }
        return inGroups + looseAlarms.filter { $0.enabled }.count
    }

    func addGroup() {
        var index = groups.count + 1
        var name = "Group \(index)"
        while groups.contains(where: { $0.name == name }) {
            index += 1
            name = "Group \(index)"
        }
        groups.append(AlarmGroup(name: name))
    }

    func deleteGroup(_ id: UUID) {
        groups.removeAll { $0.id == id }
    }

    func updateGroup(_ id: UUID, _ mutate: (inout AlarmGroup) -> Void) {
        guard let i = groups.firstIndex(where: { $0.id == id }) else { return }
        mutate(&groups[i])
    }

    func addAlarm(to groupID: UUID) {
        let cal = Calendar.current
        let next = cal.date(byAdding: .hour, value: 1, to: now) ?? now
        let hour = cal.component(.hour, from: next)
        let minute = cal.component(.minute, from: next)
        var alarm = Alarm(name: "New alarm", hour: hour, minute: minute)
        alarm.rule = .daily
        alarm.inheritsSchedule = true
        guard let i = groups.firstIndex(where: { $0.id == groupID }) else { return }
        groups[i].alarms.append(alarm)
        groups[i].open = true
    }

    func addLooseAlarm() {
        let cal = Calendar.current
        let next = cal.date(byAdding: .hour, value: 1, to: now) ?? now
        let hour = cal.component(.hour, from: next)
        let minute = cal.component(.minute, from: next)
        var alarm = Alarm(name: "New alarm", hour: hour, minute: minute)
        alarm.rule = .daily
        looseAlarms.append(alarm)
    }

    func intervalValue(_ id: UUID) -> Int {
        alarm(id)?.rule.intervalValue ?? 4
    }

    func setIntervalValue(_ id: UUID, _ value: Int) {
        let clean = min(1440, max(1, value))
        updateAlarm(id) { item in
            item.rule.intervalValue = clean
            if item.rule.intervalUnit == nil { item.rule.intervalUnit = "hour" }
            item.rule.kind = "interval"
        }
    }

    func deleteAlarm(_ id: UUID) {
        for i in groups.indices {
            groups[i].alarms.removeAll { $0.id == id }
        }
        looseAlarms.removeAll { $0.id == id }
    }

    func updateAlarm(_ id: UUID, _ mutate: (inout Alarm) -> Void) {
        for i in groups.indices {
            if let j = groups[i].alarms.firstIndex(where: { $0.id == id }) {
                mutate(&groups[i].alarms[j])
                return
            }
        }
        if let j = looseAlarms.firstIndex(where: { $0.id == id }) {
            mutate(&looseAlarms[j])
        }
    }

    func toggleWeekday(_ id: UUID, _ day: Int) {
        updateAlarm(id) { alarm in
            if alarm.rule.weekdays.contains(day) {
                alarm.rule.weekdays.remove(day)
            } else {
                alarm.rule.weekdays.insert(day)
            }
            if alarm.rule.kind != "weekly" { alarm.rule.kind = "weekly" }
        }
    }

    // MARK: - Group schedule

    func setGroupScheduleKind(_ groupID: UUID, _ kind: String) {
        updateGroup(groupID) { group in
            group.rule.kind = kind
            if kind == "weekly" && group.rule.weekdays.isEmpty {
                group.rule.weekdays = [Calendar.current.component(.weekday, from: Date())]
            }
            if kind == "interval" {
                if group.rule.intervalValue == nil { group.rule.intervalValue = 4 }
                if group.rule.intervalUnit == nil { group.rule.intervalUnit = "hour" }
            }
        }
    }

    func toggleGroupWeekday(_ groupID: UUID, _ day: Int) {
        updateGroup(groupID) { group in
            if group.rule.weekdays.contains(day) {
                group.rule.weekdays.remove(day)
            } else {
                group.rule.weekdays.insert(day)
            }
            group.rule.kind = "weekly"
        }
    }

    func groupIntervalValue(_ groupID: UUID) -> Int {
        group(groupID)?.rule.intervalValue ?? 4
    }

    func setGroupIntervalValue(_ groupID: UUID, _ value: Int) {
        updateGroup(groupID) { group in
            group.rule.intervalValue = min(1440, max(1, value))
            if group.rule.intervalUnit == nil { group.rule.intervalUnit = "hour" }
            group.rule.kind = "interval"
        }
    }

    func setGroupIntervalUnit(_ groupID: UUID, _ unit: String) {
        updateGroup(groupID) { group in
            group.rule.intervalUnit = unit
            group.rule.kind = "interval"
        }
    }

    func setRoutineEnabled(_ groupID: UUID, _ on: Bool) {
        updateGroup(groupID) { $0.routineEnabled = on }
    }

    func setRoutine(_ groupID: UUID, start: Int, end: Int) {
        updateGroup(groupID) { group in
            group.routineStart = min(23, max(0, start))
            group.routineEnd = min(23, max(0, end))
        }
    }

    /// Every firing this group has on a calendar day, for the header stats.
    func occurrences(on day: Date, in group: AlarmGroup) -> [Date] {
        let cal = Calendar.current
        let start = cal.startOfDay(for: day)
        guard let end = cal.date(byAdding: .day, value: 1, to: start) else { return [] }
        var result: [Date] = []
        for alarm in group.alarms where alarm.enabled {
            var cursor = start
            var hops = 0
            while hops < 80 {
                guard let next = nextOccurrence(of: alarm,
                                                after: cursor,
                                                rule: rule(for: alarm, in: group),
                                                window: routineWindow(for: group)),
                      next < end else { break }
                result.append(next)
                cursor = next.addingTimeInterval(1)
                hops += 1
            }
        }
        return result.sorted()
    }

    func groupStats(_ group: AlarmGroup) -> (next: Date?, today: Int, last: Date?) {
        let today = occurrences(on: now, in: group)
        let next = today.first { $0 > now }
        let last = group.alarms.compactMap { $0.lastFired }.max()
        return (next, today.count, last)
    }

    func timeDate(_ id: UUID) -> Date {
        let alarm = self.alarm(id)
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: now)
        comps.hour = alarm?.hour ?? 9
        comps.minute = alarm?.minute ?? 0
        comps.second = 0
        return Calendar.current.date(from: comps) ?? now
    }

    func setTime(_ id: UUID, _ date: Date) {
        let cal = Calendar.current
        let h = cal.component(.hour, from: date)
        let m = cal.component(.minute, from: date)
        updateAlarm(id) { alarm in
            alarm.hour = h
            alarm.minute = m
            if alarm.rule.kind == "once" {
                alarm.rule.date = cal.startOfDay(for: date)
            }
        }
    }

    // MARK: - Timers

    func startTimer(name: String, minutes: Double) {
        let seconds = max(1, minutes * 60)
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmed.isEmpty ? "Timer" : trimmed
        let timer = CountdownTimer(
            name: finalName,
            duration: seconds,
            fireAt: Date().addingTimeInterval(seconds),
            remaining: seconds,
            paused: false,
            createdAt: Date()
        )
        timers.append(timer)
        recordHistory(name: finalName, minutes: minutes)
    }

    /// Newest first, one entry per name+duration, capped at 20.
    private func recordHistory(name: String, minutes: Double) {
        var list = timerHistory
        list.removeAll { $0.name == name && abs($0.minutes - minutes) < 0.01 }
        list.insert(TimerHistoryItem(name: name, minutes: minutes, startedAt: Date()), at: 0)
        if list.count > 20 { list = Array(list.prefix(20)) }
        timerHistory = list
    }

    func restartHistory(_ item: TimerHistoryItem) {
        startTimer(name: item.name, minutes: item.minutes)
    }

    func clearHistory() {
        timerHistory = []
    }

    func pauseTimer(_ id: UUID) {
        guard let i = timers.firstIndex(where: { $0.id == id }) else { return }
        if timers[i].paused {
            let left = timers[i].remaining
            timers[i].paused = false
            timers[i].fireAt = Date().addingTimeInterval(left)
        } else {
            let left = timers[i].remaining(at: Date())
            timers[i].paused = true
            timers[i].remaining = left
            timers[i].fireAt = nil
        }
    }

    func cancelTimer(_ id: UUID) {
        timers.removeAll { $0.id == id }
    }

    // MARK: - Next up

    /// The rule an alarm actually follows: its group's, when the alarm defers
    /// to the group schedule.
    func rule(for alarm: Alarm, in group: AlarmGroup?) -> RepeatRule {
        guard let group = group, alarm.inheritsSchedule else { return alarm.rule }
        return group.rule
    }

    /// The window inside which interval alarms may ring; outside it they stay
    /// silent and the sequence resumes the next morning. An end of 0 means
    /// midnight, i.e. the window runs to the end of the day.
    func routineWindow(for group: AlarmGroup?) -> (start: Int, end: Int)? {
        guard let group = group, group.routineEnabled else { return nil }
        let end = group.routineEnd == 0 ? 24 : group.routineEnd
        guard group.routineStart < end else { return nil }
        return (group.routineStart, end)
    }

    func nextOccurrence(of alarm: Alarm,
                        after start: Date,
                        rule overrideRule: RepeatRule? = nil,
                        window: (start: Int, end: Int)? = nil) -> Date? {
        guard alarm.enabled else { return nil }
        let cal = Calendar.current
        let base = cal.startOfDay(for: start)
        let rule = overrideRule ?? alarm.rule

        func instant(on day: Date) -> Date? {
            var comps = cal.dateComponents([.year, .month, .day], from: day)
            comps.hour = alarm.hour
            comps.minute = alarm.minute
            comps.second = 0
            return cal.date(from: comps)
        }

        switch rule.kind {
        case "once":
            let day = rule.date ?? base
            guard let target = instant(on: day) else { return nil }
            return target > start ? target : nil
        case "interval":
            // Repeats from the alarm's own time, resetting each night, and —
            // when the group has routine hours — never outside that window:
            // a 4-hour medicine alarm starting 08:30 fires 08:30 · 12:30 …
            // 20:30, then 08:30 tomorrow, never 00:30.
            let step = Double(rule.intervalMinutes) * 60
            guard step >= 60 else { return nil }
            for offset in 0...400 {
                guard let day = cal.date(byAdding: .day, value: offset, to: base) else { return nil }
                guard let anchorTime = instant(on: day) else { return nil }
                var anchor = anchorTime
                if let w = window, cal.component(.hour, from: anchor) < w.start,
                   let shifted = cal.date(bySettingHour: w.start, minute: alarm.minute, second: 0, of: day) {
                    anchor = shifted
                }
                var candidate = anchor
                if candidate <= start {
                    let laps = ceil(start.timeIntervalSince(anchor) / step)
                    candidate = anchor.addingTimeInterval(laps * step)
                }
                guard let dayEnd = cal.date(byAdding: .day, value: 1, to: day), candidate < dayEnd else { continue }
                if let w = window, cal.component(.hour, from: candidate) >= w.end { continue }
                return candidate
            }
            return nil
        case "weekly":
            let days = rule.weekdays.isEmpty ? Set(1...7) : rule.weekdays
            for offset in 0...8 {
                guard let day = cal.date(byAdding: .day, value: offset, to: base) else { continue }
                let weekday = cal.component(.weekday, from: day)
                guard days.contains(weekday) else { continue }
                guard let target = instant(on: day) else { continue }
                if target > start { return target }
            }
            return nil
        default:
            for offset in 0...2 {
                guard let day = cal.date(byAdding: .day, value: offset, to: base) else { continue }
                guard let target = instant(on: day) else { continue }
                if target > start { return target }
            }
            return nil
        }
    }

    func nextUp() -> NextUp? {
        var best: NextUp?
        for g in groups where g.enabled {
            for a in g.alarms where a.enabled {
                guard let d = nextOccurrence(of: a, after: now, rule: rule(for: a, in: g), window: routineWindow(for: g)) else { continue }
                if best == nil || d < best!.date {
                    best = NextUp(date: d, title: a.name, subtitle: g.name, isTimer: false)
                }
            }
        }
        for a in looseAlarms where a.enabled {
            guard let d = nextOccurrence(of: a, after: now) else { continue }
            if best == nil || d < best!.date {
                best = NextUp(date: d, title: a.name, subtitle: "Alarm", isTimer: false)
            }
        }
        for t in timers {
            guard let fire = t.fireAt else { continue }
            if best == nil || fire < best!.date {
                best = NextUp(date: fire, title: t.name, subtitle: "Timer", isTimer: true)
            }
        }
        return best
    }

    // MARK: - Firing

    private func fireDueAlarms(_ date: Date) {
        let lookback = date.addingTimeInterval(-90)
        for gi in groups.indices {
            guard groups[gi].enabled else { continue }
            let group = groups[gi]
            for ai in groups[gi].alarms.indices {
                var alarm = groups[gi].alarms[ai]
                guard alarm.enabled else { continue }
                let effective = rule(for: alarm, in: group)
                guard let due = nextOccurrence(of: alarm, after: lookback, rule: effective, window: routineWindow(for: group)) else { continue }
                if due > date { continue }
                if let last = alarm.lastFired, last >= due { continue }
                alarm.lastFired = due
                if effective.kind == "once" { alarm.enabled = false }
                let groupName = group.name
                groups[gi].alarms[ai] = alarm
                trigger(title: alarm.name, body: groupName, speak: alarm.speak)
            }
        }
        for i in looseAlarms.indices {
            var alarm = looseAlarms[i]
            guard alarm.enabled else { continue }
            guard let due = nextOccurrence(of: alarm, after: lookback) else { continue }
            if due > date { continue }
            if let last = alarm.lastFired, last >= due { continue }
            alarm.lastFired = due
            if alarm.rule.kind == "once" { alarm.enabled = false }
            looseAlarms[i] = alarm
            trigger(title: alarm.name, body: "Alarm", speak: alarm.speak)
        }
    }

    private func fireDueTimers(_ date: Date) {
        guard !timers.isEmpty else { return }
        var finished: [CountdownTimer] = []
        for t in timers {
            guard let fire = t.fireAt, fire <= date else { continue }
            finished.append(t)
        }
        guard !finished.isEmpty else { return }
        for t in finished {
            trigger(title: t.name, body: "Timer finished", speak: true)
        }
        let ids = Set(finished.map { $0.id })
        timers.removeAll { ids.contains($0.id) }
    }

    private func trigger(title: String, body: String, speak: Bool, nagExempt: Bool = false) {
        flash = FlashItem(title: title, until: Date().addingTimeInterval(30 * 60), nagExempt: nagExempt)
        let sound = NSSound(named: "Glass") ?? NSSound(named: "Ping")
        if let s = sound {
            s.play()
        } else {
            NSSound.beep()
        }
        if speak && speakAlarmName {
            Speaker.shared.say("\(title). \(body).")
        }
        Notifier.shared.post(title: title, body: body)
    }

    /// The fired alert stays on screen — and the menu bar keeps blinking —
    /// until the user dismisses it. The 30-minute deadline is only a safety net.
    func dismissFlash() {
        flash = nil
    }

    func isFlashing(now date: Date) -> Bool {
        guard let item = flash else { return false }
        return item.until > date
    }

    // MARK: - Market sessions

    func addSession(_ id: String) {
        guard let session = MarketCatalog.session(id: id) else { return }
        guard !sessions.contains(where: { $0.id == id }) else { return }
        sessions.append(session)
    }

    func removeSession(_ id: String) {
        sessions.removeAll { $0.id == id }
    }

    func toggleSessionInMenuBar(_ id: String) {
        guard let index = sessions.firstIndex(where: { $0.id == id }) else { return }
        sessions[index].inMenuBar.toggle()
    }

    var availableSessions: [MarketSession] {
        MarketCatalog.all.filter { candidate in
            !sessions.contains(where: { $0.id == candidate.id })
        }
    }

    func sessionOverlaps() -> [SessionOverlap] {
        MarketCatalog.overlaps(sessions, on: now, zone: .current)
    }

    /// Nearest open/close among the starred sessions: "NYSE opens in 42m".
    func nextSessionEvent() -> (short: String, opening: Bool, date: Date)? {
        var best: (String, Bool, Date)?
        for session in sessions where session.inMenuBar {
            guard let event = session.nextEvent(after: now) else { continue }
            if best == nil || event.at < best!.2 {
                best = (session.short, event.opening, event.at)
            }
        }
        guard let found = best else { return nil }
        return (found.0, found.1, found.2)
    }

    // MARK: - Prayer times

    var prayerZone: TimeZone { TimeZone(identifier: prayerZoneID) ?? .current }
    var prayerMethodValue: PrayerMethod { PrayerMethod(rawValue: prayerMethod) ?? .jakim }

    func prayerDay(for date: Date) -> PrayerDay? {
        PrayerCalculator.times(date: date,
                               latitude: prayerLatitude,
                               longitude: prayerLongitude,
                               zone: prayerZone,
                               method: prayerMethodValue,
                               asrHanafi: prayerAsrHanafi)
    }

    func nextPrayer(after date: Date) -> PrayerTime? {
        if let today = prayerDay(for: date), let next = today.next(after: date) { return next }
        return prayerDay(for: date.addingTimeInterval(86_400))?.next(after: date)
    }

    /// One chime per prayer, no repeat — this is a reminder, not an alarm clock.
    private func tickPrayer(_ date: Date) {
        guard prayerEnabled, prayerChime else { return }
        guard let today = prayerDay(for: date) else { return }
        let lookback = date.addingTimeInterval(-90)
        for prayer in today.all where prayer.isPrayer {
            guard prayer.date > lookback, prayer.date <= date else { continue }
            let key = prayer.name + clockText(prayer.date)
            guard key != lastPrayerKey else { return }
            lastPrayerKey = key
            trigger(title: prayer.name, body: "Prayer time", speak: true, nagExempt: true)
            return
        }
    }

    // MARK: - Countdowns

    func addCountdown(title: String, date: Date, yearly: Bool) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        countdowns.append(
            CountdownItem(title: trimmed.isEmpty ? "Countdown" : trimmed, date: date, yearly: yearly)
        )
    }

    func removeCountdown(_ id: UUID) {
        countdowns.removeAll { $0.id == id }
    }

    func toggleCountdownInMenuBar(_ id: UUID) {
        guard let index = countdowns.firstIndex(where: { $0.id == id }) else { return }
        countdowns[index].inMenuBar.toggle()
    }

    func setCountdownYearly(_ id: UUID, _ yearly: Bool) {
        guard let index = countdowns.firstIndex(where: { $0.id == id }) else { return }
        countdowns[index].yearly = yearly
    }

    /// Ask once, then mirror whatever the Reminders app already knows.
    func importFromReminders(completion: @escaping (Bool) -> Void = { _ in }) {
        RemindersBridge.shared.requestAccess { [weak self] granted in
            guard let self, granted else {
                completion(false)
                return
            }
            RemindersBridge.shared.fetchDue { items in
                self.mergeReminders(items)
                completion(true)
            }
        }
    }

    /// Merge on the reminder identifier: re-importing refreshes a date instead
    /// of adding a duplicate, and never clears a star the user set.
    func mergeReminders(_ items: [CountdownItem]) {
        for item in items {
            if let reminderID = item.reminderID,
               let index = countdowns.firstIndex(where: { $0.reminderID == reminderID }) {
                countdowns[index].title = item.title
                countdowns[index].date = item.date
            } else {
                countdowns.append(item)
            }
        }
    }

    var sortedCountdowns: [CountdownItem] {
        countdowns.sorted { $0.nextDate(after: now) < $1.nextDate(after: now) }
    }

    // MARK: - Snooze, nag, and missed alarms

    /// Push the alert away for a few minutes. It comes back once, with the same
    /// title, so you know what it was for.
    func snoozeCurrent() {
        guard let item = flash else { return }
        snoozes.append(Snooze(title: item.title, fireAt: Date().addingTimeInterval(Double(snoozeMinutes) * 60)))
        flash = nil
        lastNagAt = nil
    }

    func cancelSnoozes() {
        snoozes.removeAll()
    }

    func snoozesDueText() -> String {
        guard !snoozes.isEmpty else { return "" }
        let next = snoozes.map { $0.fireAt }.min() ?? Date()
        return "\(snoozes.count) snoozed · back \(clockText(next))"
    }

    private func fireDueSnoozes(_ date: Date) {
        guard !snoozes.isEmpty else { return }
        let due = snoozes.filter { $0.fireAt <= date }
        guard !due.isEmpty else { return }
        snoozes.removeAll { $0.fireAt <= date }
        for item in due {
            trigger(title: item.title, body: "Snoozed", speak: true)
        }
    }

    /// Re-ring while an alert sits on screen, so a passed-out look at the clock
    /// doesn't lose it. Cheap: it rides the one-second tick instead of owning a
    /// second timer.
    private func nagIfNeeded(_ date: Date) {
        guard nagEnabled, let item = flash, !item.nagExempt else {
            lastNagAt = nil
            return
        }
        if let last = lastNagAt, date.timeIntervalSince(last) < 60 { return }
        lastNagAt = date
        let sound = NSSound(named: "Glass") ?? NSSound(named: "Ping")
        if let s = sound {
            s.play()
        } else {
            NSSound.beep()
        }
        if let title = flash?.title, speakAlarmName {
            Speaker.shared.say(title)
        }
    }

    /// A gap between ticks bigger than three minutes means the Mac slept, or the
    /// app was closed. Anything that should have rung inside that gap is
    /// reported once, instead of silently vanishing or firing in a burst.
    private func sweepMissed(_ date: Date) {
        let start = lastSweep
        lastSweep = date
        guard date.timeIntervalSince(start) > 180 else { return }
        // A week-old gap is history, not news.
        let from = max(start, date.addingTimeInterval(-24 * 3600))
        let end = date.addingTimeInterval(-120)
        guard end > from else { return }
        let found = occurrences(from: from, to: end)
        guard let latest = found.last else { return }
        missed = MissedSummary(count: found.count, latestTitle: latest.1, latestDate: latest.0)
    }

    private func occurrences(from start: Date, to end: Date) -> [(Date, String)] {
        var found: [(Date, String)] = []
        for group in groups where group.enabled {
            let rule = group.rule
            let window = routineWindow(for: group)
            for alarm in group.alarms where alarm.enabled {
                found.append(contentsOf: occurrences(of: alarm,
                                                      rule: alarm.inheritsSchedule ? rule : alarm.rule,
                                                      window: window,
                                                      from: start, to: end, limit: 24))
            }
        }
        for alarm in looseAlarms where alarm.enabled {
            found.append(contentsOf: occurrences(of: alarm, rule: alarm.rule, window: nil,
                                                 from: start, to: end, limit: 24))
        }
        return found.sorted { $0.0 < $1.0 }
    }

    private func occurrences(of alarm: Alarm,
                             rule: RepeatRule,
                             window: (start: Int, end: Int)?,
                             from start: Date,
                             to end: Date,
                             limit: Int) -> [(Date, String)] {
        var out: [(Date, String)] = []
        var cursor = start
        var loopGuard = 0
        while loopGuard < limit,
              let next = nextOccurrence(of: alarm, after: cursor, rule: rule, window: window),
              next <= end {
            out.append((next, alarm.name))
            cursor = next.addingTimeInterval(1)
            loopGuard += 1
        }
        return out
    }

    func ringMissedOnce() {
        guard let summary = missed else { return }
        missed = nil
        trigger(title: summary.latestTitle, body: "Missed alarm", speak: true)
    }

    func skipMissed() {
        missed = nil
    }

    // MARK: - Day progress

    func dayProgressPercent(_ date: Date) -> Int {
        let cal = Calendar.current
        let start = cal.startOfDay(for: date)
        guard let end = cal.date(byAdding: .day, value: 1, to: start), end > start else { return 0 }
        let fraction = date.timeIntervalSince(start) / end.timeIntervalSince(start)
        return min(100, max(0, Int((fraction * 100).rounded())))
    }

    func weekNumberText(_ date: Date) -> String {
        let week = Calendar.current.component(.weekOfYear, from: date)
        return "W" + String(format: "%02d", week)
    }

    // MARK: - Talking clock

    private func tickTalkingClock(_ date: Date) {
        guard talkingInterval > 0 else { return }
        let cal = Calendar.current
        let second = cal.component(.second, from: date)
        guard second <= 1 else { return }
        let minute = cal.component(.minute, from: date)
        guard minute % talkingInterval == 0 else { return }
        let key = clockText(date) + "|" + String(cal.component(.hour, from: date))
        guard key != lastSpokenKey else { return }
        lastSpokenKey = key
        Speaker.shared.say("It is \(spoken(date)).")
    }

    // MARK: - Formatting

    func clockText(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    func spoken(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "h:mm a"
        return f.string(from: date)
    }

    func countdownText(_ date: Date) -> String {
        let seconds = Int(max(0, date.timeIntervalSince(now)))
        if seconds < 60 { return "in <1m" }
        let minutes = seconds / 60
        if minutes < 60 { return "in \(minutes)m" }
        let hours = minutes / 60
        let rem = minutes % 60
        if rem == 0 { return "in \(hours)h" }
        return "in \(hours)h \(rem)m"
    }

    struct MenuBarSegment {
        var text: String
        var symbol: String?
    }

    /// What the menu bar actually draws: the alarm/timer part, then one entry
    /// per city the user starred. Icons are SF Symbol names.
    func menuBarSegments() -> [MenuBarSegment] {
        // A fired alert always shows in full, whatever the display options say.
        if let f = flash, f.until > now {
            return [MenuBarSegment(text: f.title, symbol: "bell.badge.fill")]
        }

        var segments: [MenuBarSegment] = []

        if showAlarmSegment, let n = nextUp() {
            var parts: [String] = []
            if showTime { parts.append(clockText(n.date)) }

            // Name and countdown read as one phrase: "Dinner in 32m".
            var phrase = ""
            if showName && !n.title.isEmpty { phrase = n.title }
            if showCountdown {
                let countdown = countdownText(n.date)
                phrase += phrase.isEmpty ? countdown : " \(countdown)"
            }
            if !phrase.isEmpty { parts.append(phrase) }

            if !parts.isEmpty {
                segments.append(MenuBarSegment(text: parts.joined(separator: " · "), symbol: nil))
            }
        } else if showAlarmSegment, showTime {
            segments.append(MenuBarSegment(text: clockText(now), symbol: nil))
        }

        // Desk facts: which week it is, and how much of the day is gone.
        if showWeekNumber {
            segments.append(MenuBarSegment(text: weekNumberText(now), symbol: nil))
        }
        if showDayProgress {
            segments.append(MenuBarSegment(text: "\(dayProgressPercent(now))%", symbol: nil))
        }

        // The nearest starred countdown: "SG trip in 15d".
        if showCountdownsInMenuBar,
           let pinned = countdowns.filter({ $0.inMenuBar })
            .min(by: { $0.nextDate(after: now) < $1.nextDate(after: now) }) {
            segments.append(MenuBarSegment(
                text: "\(pinned.title) \(pinned.countdownText(from: now))",
                symbol: nil
            ))
        }

        // Session boundary and the next prayer, when the user asked for them.
        if showSessionsInMenuBar, let event = nextSessionEvent() {
            let verb = event.opening ? "opens" : "closes"
            let suffix = showSessionCountdown ? " \(countdownText(event.date))" : ""
            segments.append(MenuBarSegment(text: "\(event.short) \(verb)\(suffix)", symbol: nil))
        }
        if prayerInMenuBar, prayerEnabled, let prayer = nextPrayer(after: now) {
            let suffix = showPrayerCountdown ? " \(countdownText(prayer.date))" : ""
            segments.append(MenuBarSegment(text: "\(prayer.name)\(suffix)", symbol: nil))
        }

        for city in worldCities where city.inMenuBar && showCitiesInMenuBar {
            segments.append(MenuBarSegment(
                text: "\(city.code) \(city.timeText(at: now))",
                symbol: showDayNight ? city.daySymbol(at: now) : nil
            ))
        }

        return segments
    }

    func menuBarTitle() -> String {
        menuBarSegments().map { $0.text }.joined(separator: "  ")
    }

    /// Unicode stand-ins for the SF Symbols, so the menu bar and the Settings
    /// sample agree — and so the glyphs inherit the menu bar's own text colour.
    static func glyphText(for symbol: String) -> String {
        switch symbol {
        case "sun.max.fill": return "\u{2600}\u{FE0E}"      // ☀︎
        case "moon.stars.fill": return "\u{263E}\u{FE0E}"   // ☾︎
        case "bell.badge.fill": return "\u{23F0}"           // ⏰
        default: return ""
        }
    }

    /// What the menu bar will read, glyphs included — used by the Settings preview.
    func menuBarPreviewText() -> String {
        menuBarSegments().map { segment -> String in
            guard let symbol = segment.symbol else { return segment.text }
            let mark = ClockStore.glyphText(for: symbol)
            return mark.isEmpty ? segment.text : "\(mark) \(segment.text)"
        }
        .joined(separator: "  ")
    }

    // MARK: - World clock

    func addCity(_ city: WorldCity) {
        guard !worldCities.contains(where: { $0.id == city.id }) else { return }
        var item = city
        item.inMenuBar = true
        worldCities.append(item)
    }

    func removeCity(_ id: String) {
        worldCities.removeAll { $0.id == id }
    }

    func moveCity(from: Int, to: Int) {
        guard worldCities.indices.contains(from) else { return }
        let city = worldCities.remove(at: from)
        let target = min(max(0, to), worldCities.count)
        worldCities.insert(city, at: target)
    }

    func toggleCityInMenuBar(_ id: String) {
        guard let index = worldCities.firstIndex(where: { $0.id == id }) else { return }
        worldCities[index].inMenuBar.toggle()
    }

    func nextUpText() -> String {
        guard let n = nextUp() else { return "nothing scheduled" }
        return "\(clockText(n.date)) \(n.title) · \(countdownText(n.date))"
    }

    // MARK: - Demo data

    func seedStarterGroup() {
        guard groups.isEmpty else { return }
        var group = AlarmGroup(name: "Eat Medicine")
        var alarm = Alarm(name: "Take medicine", hour: 9, minute: 0)
        alarm.rule = .weekly([2, 3, 4, 5, 6])
        group.alarms.append(alarm)
        groups.append(group)
    }
}
