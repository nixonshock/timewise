import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct WorldView: View {
    @ObservedObject var store: ClockStore
    @State private var query = ""
    @State private var draggingCityID: String?

    private var results: [WorldCity] {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return [] }
        let added = Set(store.worldCities.map { $0.id })
        return Array(WorldCatalog.matches(query).filter { !added.contains($0.id) }.prefix(8))
    }

    @State private var mode = 0

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $mode) {
                Text("Clocks").tag(0)
                Text("Planner").tag(1)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 18)
            .padding(.top, 14)

            if mode == 0 {
                clocks
            } else {
                PlannerView(store: store)
            }
        }
    }

    private var clocks: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                header
                searchField
                if !results.isEmpty {
                    resultsCard
                }
                if store.worldCities.isEmpty {
                    emptyCard
                } else {
                    SectionLabel(text: "Cities")
                        .padding(.top, 6)
                    VStack(spacing: 8) {
                        ForEach(store.worldCities) { city in
                            cityRow(city)
                                .onDrag {
                                    draggingCityID = city.id
                                    return NSItemProvider(object: city.id as NSString)
                                }
                                .onDrop(
                                    of: [UTType.text],
                                    delegate: CityDropDelegate(
                                        target: city,
                                        store: store,
                                        dragging: $draggingCityID
                                    )
                                )
                        }
                    }
                }
            }
            .padding(18)
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("World clock")
                    .font(.system(size: 19, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
    }

    private var subtitle: String {
        let total = store.worldCities.count
        let pinned = store.worldCities.filter { $0.inMenuBar }.count
        if total == 0 { return "Pick the cities you care about — they can live in the menu bar too." }
        return "\(total) cit\(total == 1 ? "y" : "ies") · \(pinned) in the menu bar"
    }

    private var searchField: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
            TextField("Add a city — try “Tokyo”, “LON” or “Japan”", text: $query)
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
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .padding(.top, 4)
    }

    private var resultsCard: some View {
        VStack(spacing: 0) {
            ForEach(results) { city in
                Button {
                    store.addCity(city)
                    query = ""
                } label: {
                    HStack(spacing: 9) {
                        Image(systemName: city.daySymbol(at: store.now))
                            .font(.system(size: 11))
                            .foregroundColor(city.isDaytime(at: store.now) ? .orange : .indigo)
                            .frame(width: 16)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(city.name)
                                .font(.system(size: 12.5, weight: .medium))
                            Text(city.region)
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Text(city.timeText(at: store.now))
                            .font(.system(size: 12).monospacedDigit())
                            .foregroundColor(.secondary)
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 13))
                            .foregroundColor(.accentColor)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if city.id != results.last?.id {
                    Divider().opacity(0.25).padding(.leading, 37)
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private var emptyCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Text("No cities yet")
                    .font(.system(size: 13, weight: .medium))
                Text("Add a city above. Starred cities show as “☀ LON 06:41” in the menu bar, next to your next alarm.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 6)
    }

    private func cityRow(_ city: WorldCity) -> some View {
        let daytime = city.isDaytime(at: store.now)
        return HStack(spacing: 12) {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(.secondary.opacity(0.55))
                .frame(width: 10)
                .help("Drag to reorder")

            Image(systemName: city.daySymbol(at: store.now))
                .font(.system(size: 15))
                .foregroundColor(daytime ? .orange : .indigo)
                .frame(width: 22)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(city.name)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                    Text(city.code)
                        .font(.system(size: 8.5, weight: .semibold))
                        .kerning(0.4)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Color.secondary.opacity(0.14)))
                }
                Text("\(city.region) · \(city.offsetText(at: store.now)) · \(city.dayText(at: store.now))")
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(city.timeText(at: store.now))
                .font(.system(size: 20, weight: .medium).monospacedDigit())
                .frame(width: 92, alignment: .trailing)

            Button {
                store.toggleCityInMenuBar(city.id)
            } label: {
                Image(systemName: city.inMenuBar ? "star.fill" : "star")
                    .font(.system(size: 12))
                    .foregroundColor(city.inMenuBar ? .orange : .secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(city.inMenuBar ? "Hide from the menu bar" : "Show in the menu bar")

            IconButton(symbol: "minus.circle", help: "Remove city") {
                store.removeCity(city.id)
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
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(city.inMenuBar ? Color.orange.opacity(0.75) : Color.clear)
                .frame(width: 3)
                .padding(.vertical, 9)
                .padding(.leading, 1)
        }
    }
}

/// Reorders the list while the row is still moving, so it settles into place
/// before you let go — the same feel as Finder.
struct CityDropDelegate: DropDelegate {
    let target: WorldCity
    let store: ClockStore
    @Binding var dragging: String?

    func dropEntered(info: DropInfo) {
        guard let draggingID = dragging,
              draggingID != target.id,
              let from = store.worldCities.firstIndex(where: { $0.id == draggingID }),
              let to = store.worldCities.firstIndex(where: { $0.id == target.id })
        else { return }
        withAnimation(.easeInOut(duration: 0.16)) {
            store.moveCity(from: from, to: to > from ? to + 1 : to)
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        dragging = nil
        return true
    }
}
