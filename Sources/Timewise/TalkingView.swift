import SwiftUI

struct TalkingView: View {
    @ObservedObject var store: ClockStore

    private let intervals = [0, 1, 2, 3, 5, 10, 15, 30, 60]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                picker
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel(text: "Voice")
                        Picker("Speed", selection: Binding(
                            get: { store.speechSpeed },
                            set: { store.speechSpeed = $0 }
                        )) {
                            Text("Slow").tag("slow")
                            Text("Normal").tag("normal")
                            Text("Fast").tag("fast")
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()

                        Text("Timewise speaks with the macOS system voice. If you hear nothing, check System Settings › Sound › Output.")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 10) {
                            Button {
                                Speaker.shared.say("It is \(store.spoken(store.now)). Timewise is speaking.")
                            } label: {
                                Text("Speak the time now")
                                    .font(.system(size: 12, weight: .medium))
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 5)
                                    .background(Capsule().fill(Color.accentColor))
                                    .foregroundColor(.white)
                            }
                            .buttonStyle(.plain)

                            Button("Stop") { Speaker.shared.stop() }
                                .buttonStyle(.plain)
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel(text: "Alarm announcements")
                        Toggle("Speak the alarm name when it fires", isOn: Binding(
                            get: { store.speakAlarmName },
                            set: { store.speakAlarmName = $0 }
                        ))
                        .toggleStyle(.switch)
                        .font(.system(size: 12))
                        Text("Alarms always play a chime and post a notification; this switch controls the voice.")
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(18)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Talking clock")
                .font(.system(size: 19, weight: .semibold))
            Text(store.talkingInterval == 0
                 ? "Off — the clock stays silent."
                 : "Announces the time every \(store.talkingInterval) minute\(store.talkingInterval == 1 ? "" : "s").")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
        }
    }

    private var picker: some View {
        Card {
            VStack(alignment: .leading, spacing: 9) {
                SectionLabel(text: "Announce the time every")
                HStack(spacing: 6) {
                    ForEach(intervals, id: \.self) { value in
                        Button {
                            store.talkingInterval = value
                        } label: {
                            Text(shortLabel(value))
                                .font(.system(size: 11.5, weight: .medium))
                                .frame(minWidth: 28)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(store.talkingInterval == value
                                              ? Color.accentColor.opacity(0.20)
                                              : Color.secondary.opacity(0.09))
                                )
                                .foregroundColor(store.talkingInterval == value ? .accentColor : .primary)
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private func shortLabel(_ value: Int) -> String {
        if value == 0 { return "Off" }
        if value == 60 { return "1h" }
        return "\(value)m"
    }
}
