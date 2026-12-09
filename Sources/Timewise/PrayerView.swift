import SwiftUI

struct PrayerView: View {
    @ObservedObject var store: ClockStore
    @State private var query = ""

    private var results: [WorldCity] {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return [] }
        return Array(WorldCatalog.matches(text).prefix(6))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                header
                locationCard
                settingsCard
                timesCard
                footnote
            }
            .padding(18)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Prayer times")
                .font(.system(size: 19, weight: .semibold))
            Text("\(store.prayerCityName) · \(store.prayerMethodValue.title)")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
        }
    }

    // MARK: - Location

    private var locationCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 9) {
                SectionLabel(text: "Location")

                HStack(spacing: 7) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    TextField("Change location — try “Kuala Lumpur”, “Makkah”, “London”", text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                    if !query.isEmpty {
                        Button {
                            query = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor))
                )

                if !results.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(results) { city in
                            Button {
                                apply(city)
                            } label: {
                                HStack(spacing: 8) {
                                    Text(city.name)
                                        .font(.system(size: 12))
                                    Text(city.region)
                                        .font(.system(size: 10))
                                        .foregroundColor(.secondary)
                                    Spacer()
                                    Text(String(format: "%.2f, %.2f", city.latitude, city.longitude))
                                        .font(.system(size: 9.5).monospacedDigit())
                                        .foregroundColor(.secondary)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if city.id != results.last?.id {
                                Divider().opacity(0.2)
                            }
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Color.primary.opacity(0.04))
                    )
                }

                Text("Coordinates come from the same city catalog as the world clock, so the arithmetic matches the place you picked.")
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Settings

    private var settingsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(text: "Calculation")
                HStack(spacing: 10) {
                    Picker("", selection: Binding(
                        get: { store.prayerMethodValue },
                        set: { store.prayerMethod = $0.rawValue }
                    )) {
                        ForEach(PrayerMethod.allCases) { method in
                            Text(method.title).tag(method)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 220)

                    Picker("", selection: Binding(
                        get: { store.prayerAsrHanafi },
                        set: { store.prayerAsrHanafi = $0 }
                    )) {
                        Text("Asar: Shafi").tag(false)
                        Text("Asar: Hanafi").tag(true)
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 132)
                    Spacer()
                }

                Divider().opacity(0.4)

                Toggle("Chime at each prayer (once)", isOn: Binding(
                    get: { store.prayerEnabled && store.prayerChime },
                    set: { store.prayerEnabled = $0; store.prayerChime = $0 }
                ))
                .toggleStyle(.switch)
                .font(.system(size: 12))

                Toggle("Show the next prayer in the menu bar", isOn: Binding(
                    get: { store.prayerInMenuBar },
                    set: { store.prayerInMenuBar = $0 }
                ))
                .toggleStyle(.switch)
                .font(.system(size: 12))
                .disabled(!store.prayerEnabled)
                .opacity(store.prayerEnabled ? 1 : 0.5)

                Text("Rings once and speaks the name — it is exempt from the repeat-until-dismissed setting, so a meeting is never interrupted twice.")
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Times

    private var timesCard: some View {
        let day = store.prayerDay(for: store.now)
        let next = day?.next(after: store.now)
        return Card {
            VStack(alignment: .leading, spacing: 0) {
                SectionLabel(text: "Today")
                    .padding(.bottom, 8)

                if let day {
                    ForEach(day.all) { prayer in
                        let isNext = next?.name == prayer.name
                        HStack(spacing: 10) {
                            Image(systemName: prayer.isPrayer ? "moon.stars.fill" : "sunrise.fill")
                                .font(.system(size: 10))
                                .foregroundColor(prayer.isPrayer ? .indigo : .orange.opacity(0.7))
                                .frame(width: 16)
                            Text(prayer.name)
                                .font(.system(size: 12.5, weight: isNext ? .semibold : .regular))
                                .foregroundColor(prayer.isPrayer ? .primary : .secondary)
                            if isNext {
                                Text(store.countdownText(prayer.date))
                                    .font(.system(size: 9.5, weight: .medium))
                                    .foregroundColor(.accentColor)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(Color.accentColor.opacity(0.14)))
                            }
                            Spacer()
                            Text(clockText(prayer.date))
                                .font(.system(size: 14, weight: isNext ? .semibold : .regular).monospacedDigit())
                                .foregroundColor(prayer.date < store.now ? .secondary : .primary)
                        }
                        .padding(.vertical, 6)
                        if prayer.id != day.all.last?.id {
                            Divider().opacity(0.18)
                        }
                    }
                } else {
                    Text("The sun does not reach these angles at this latitude on this date — try another method or location.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var footnote: some View {
        Text("Computed on the machine from the sun's position — no network, no API. Fajr \(angleText(store.prayerMethodValue.fajrAngle))°, Isha \(ishaAngleText). Zohor carries a two-minute safety margin, as JAKIM's tables do.")
            .font(.system(size: 10))
            .foregroundColor(.secondary.opacity(0.85))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 2)
    }

    private var ishaAngleText: String {
        if let angle = store.prayerMethodValue.ishaAngle {
            return "\(angleText(angle))°"
        }
        return "\(store.prayerMethodValue.ishaIntervalMinutes) min after Maghrib"
    }

    private func angleText(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
    }

    private func clockText(_ date: Date) -> String {
        let f = DateFormatter()
        f.timeZone = store.prayerZone
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    private func apply(_ city: WorldCity) {
        store.prayerCityName = city.name
        store.prayerLatitude = city.latitude
        store.prayerLongitude = city.longitude
        store.prayerZoneID = city.id
        query = ""
    }
}
