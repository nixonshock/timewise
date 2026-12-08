import AppKit
import SwiftUI

// MARK: - Small shared building blocks

struct SectionLabel: View {
    var text: String

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .semibold))
            .kerning(0.6)
            .foregroundColor(.secondary)
    }
}

struct Card<Content: View>: View {
    var content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )
    }
}

/// A circle the whole row can click — a native checkbox only responds on its glyph.
struct CheckCircle: View {
    var isOn: Bool
    var action: () -> Void

    var body: some View {
        Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
            .font(.system(size: 15))
            .foregroundColor(isOn ? .accentColor : Color.secondary.opacity(0.6))
            .frame(width: 22, height: 22)
            .contentShape(Rectangle())
            .onTapGesture { action() }
    }
}

struct WeekdayChip: View {
    var symbol: String
    var isOn: Bool
    var action: () -> Void

    var body: some View {
        Text(symbol)
            .font(.system(size: 10, weight: .semibold))
            .frame(width: 20, height: 20)
            .background(
                Circle().fill(isOn ? Color.accentColor.opacity(0.9) : Color.secondary.opacity(0.12))
            )
            .foregroundColor(isOn ? .white : .secondary)
            .contentShape(Circle())
            .onTapGesture { action() }
    }
}

struct PillButton: View {
    var title: String
    var isOn: Bool = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    Capsule().fill(isOn ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.10))
                )
                .foregroundColor(isOn ? .accentColor : .primary)
        }
        .buttonStyle(.plain)
    }
}

struct IconButton: View {
    var symbol: String
    var help: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)
                .frame(width: 22, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

/// Capsule that fills left→right as a timer elapses, with a knob at the head.
/// Animated one second at a time so it glides instead of stepping.
struct ProgressFill: View {
    var progress: Double
    var tint: Color
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geometry in
            let fraction = min(1, max(0, progress))
            let filled = fraction * geometry.size.width
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.10))
                if filled > 0.5 {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [tint.opacity(0.75), tint],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: filled)
                        .overlay(alignment: .trailing) {
                            Circle()
                                .fill(Color.white.opacity(0.92))
                                .frame(width: height * 1.5, height: height * 1.5)
                                .padding(.trailing, height * 0.25)
                        }
                }
            }
        }
        .frame(height: height)
        .animation(.linear(duration: 1), value: progress)
    }
}

extension TimeInterval {
    var clockCountdown: String {
        let total = Int(max(0, self))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }
}
