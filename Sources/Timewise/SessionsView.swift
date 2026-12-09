import SwiftUI

struct SessionsView: View {
    @ObservedObject var store: ClockStore
    @State private var pendingPick = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                header
                addCard
                if store.sessions.isEmpty {
                    emptyCard
                } else {
                    if store.sessions.count > 1 {
                        overlapCard
                    }
                    SectionLabel(text: "Sessions")
                        .padding(.top, 4)
                    VStack(spacing: 8) {
                        ForEach(store.sessions) { session in
                            row(session)
                        }
                    }
                }
            }
            .padding(18)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Market sessions")
                .font(.system(size: 19, weight: .semibold))
            Text(store.sessions.isEmpty
                 ? "Open and close times for the exchanges you follow, with the overlaps that matter."
                 : "\(store.sessions.count) session\(store.sessions.count == 1 ? "" : "s") · \(store.sessions.filter { $0.inMenuBar }.count) in the menu bar")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
        }
    }

    private var addCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                SectionLabel(text: "Add a session")
                if store.availableSessions.isEmpty {
                    Text("Everything in the catalog is already added.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                } else {
                    HStack(spacing: 8) {
                        Menu {
                            ForEach(store.availableSessions) { candidate in
                                Button("\(candidate.name) · \(candidate.hoursText)") {
                                    store.addSession(candidate.id)
                                }
                            }
                        } label: {
                            Label("Pick a market", systemImage: "plus.circle")
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .menuStyle(.borderlessButton)
                        .frame(width: 160)
                        Spacer()
                    }
                }
                Text("Times are the exchange's own local hours. Overlaps are computed in your timezone, so they match your day.")
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var overlapCard: some View {
        let overlaps = store.sessionOverlaps()
        return Card {
            VStack(alignment: .leading, spacing: 6) {
                SectionLabel(text: "Overlaps today")
                if overlaps.isEmpty {
                    Text("No session overlap today — check back on a weekday.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                } else {
                    ForEach(overlaps.prefix(4)) { overlap in
                        HStack(spacing: 8) {
                            Text("\(overlap.a) – \(overlap.b)")
                                .font(.system(size: 12, weight: .medium))
                            Text("\(store.clockText(overlap.start))–\(store.clockText(overlap.end))")
                                .font(.system(size: 11.5).monospacedDigit())
                                .foregroundColor(.secondary)
                            Spacer()
                            Text(duration(overlap.minutes))
                                .font(.system(size: 11).monospacedDigit())
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
        }
    }

    private var emptyCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Text("No sessions yet")
                    .font(.system(size: 13, weight: .medium))
                Text("Add Tokyo, London or New York. Star one and the menu bar shows “NYSE opens in 42m”.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 4)
    }

    private func row(_ session: MarketSession) -> some View {
        let open = session.isOpen(at: store.now)
        let event = session.nextEvent(after: store.now)
        return HStack(spacing: 12) {
            Circle()
                .fill(open ? Color.green : Color.secondary.opacity(0.4))
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(session.name)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                    Text(session.short)
                        .font(.system(size: 8.5, weight: .semibold))
                        .kerning(0.4)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Color.secondary.opacity(0.14)))
                    Text(open ? "OPEN" : "CLOSED")
                        .font(.system(size: 8.5, weight: .semibold))
                        .kerning(0.4)
                        .foregroundColor(open ? .green : .secondary)
                }
                Text("\(session.hoursText) local · \(session.localTimeText(at: store.now)) there" + eventText(event))
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Button {
                store.toggleSessionInMenuBar(session.id)
            } label: {
                Image(systemName: session.inMenuBar ? "star.fill" : "star")
                    .font(.system(size: 12))
                    .foregroundColor(session.inMenuBar ? .orange : .secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(session.inMenuBar ? "Hide from the menu bar" : "Show in the menu bar")

            IconButton(symbol: "minus.circle", help: "Remove session") {
                store.removeSession(session.id)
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
    }

    private func eventText(_ event: (opening: Bool, at: Date)?) -> String {
        guard let event else { return "" }
        let verb = event.opening ? "opens" : "closes"
        return " · \(verb) \(store.countdownText(event.at))"
    }

    private func duration(_ minutes: Int) -> String {
        let hours = minutes / 60
        let rest = minutes % 60
        if hours == 0 { return "\(rest)m" }
        return rest == 0 ? "\(hours)h" : "\(hours)h \(rest)m"
    }
}
