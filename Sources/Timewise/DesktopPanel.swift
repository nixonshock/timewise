import AppKit
import CoreGraphics
import SwiftUI

/// A window that lives on the desktop itself: above the wallpaper, below other
/// apps' windows — where macOS puts its own desktop widgets. Not a WidgetKit
/// widget, so it needs no Developer ID and can be dragged anywhere.
final class DesktopPanel: NSPanel {
    init(size: NSSize) {
        super.init(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = false
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)))
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        isMovableByWindowBackground = true
        animationBehavior = .none
        appearance = NSAppearance(named: .darkAqua)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class DesktopPanelController: NSObject, NSWindowDelegate {
    static let shared = DesktopPanelController()

    private var store: ClockStore?
    private var panel: DesktopPanel?

    private let panelSize = NSSize(width: 268, height: 118)
    private let originKey = "desktopPanelOrigin"

    func install(store: ClockStore) {
        self.store = store
        applyVisibility()
    }

    func applyVisibility() {
        guard let store = store else { return }
        if store.showDesktopPanel {
            show()
        } else {
            panel?.orderOut(nil)
        }
    }

    private func show() {
        guard let store = store else { return }
        if panel == nil {
            let host = NSHostingView(rootView: DesktopClockView(store: store))
            host.frame = NSRect(origin: .zero, size: panelSize)
            let window = DesktopPanel(size: panelSize)
            window.contentView = host
            window.delegate = self
            window.setFrameOrigin(savedOrigin())
            panel = window
        }
        panel?.orderFrontRegardless()
    }

    private func savedOrigin() -> NSPoint {
        if let saved = UserDefaults.standard.string(forKey: originKey) {
            let parts = saved.split(separator: ",").compactMap { Double($0) }
            if parts.count == 2 {
                return NSPoint(x: parts[0], y: parts[1])
            }
        }
        guard let visible = NSScreen.main?.visibleFrame else { return NSPoint(x: 120, y: 120) }
        return NSPoint(x: visible.maxX - panelSize.width - 28, y: visible.minY + 28)
    }

    func windowDidMove(_ notification: Notification) {
        guard let panel = panel else { return }
        let origin = panel.frame.origin
        UserDefaults.standard.set("\(origin.x),\(origin.y)", forKey: originKey)
    }
}

struct DesktopClockView: View {
    @ObservedObject var store: ClockStore

    var body: some View {
        let alerting = store.isFlashing(now: store.now)
        let blinkOn = Int(store.now.timeIntervalSince1970) % 2 == 0
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(alerting ? "ALARM" : "NEXT UP")
                    .font(.system(size: 9, weight: .semibold))
                    .kerning(0.7)
                    .foregroundColor(alerting ? .orange : .secondary)
                Spacer()
                if !alerting {
                    Button {
                        AppDelegate.shared.showMainWindow()
                    } label: {
                        Image(systemName: "arrow.up.forward.square")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .frame(width: 16, height: 14)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Open Timewise")
                }
            }

            if alerting, let alert = store.flash {
                Text(alert.title)
                    .font(.system(size: 19, weight: .semibold))
                    .lineLimit(2)
                    .foregroundColor(.orange)
                    .opacity(blinkOn ? 1 : 0.30)
                Spacer(minLength: 2)
                Button {
                    store.dismissFlash()
                } label: {
                    Text("Dismiss")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.orange.opacity(0.18)))
                }
                .buttonStyle(.plain)
                .opacity(blinkOn ? 1 : 0.45)
            } else if let next = store.nextUp() {
                Text(store.clockText(next.date))
                    .font(.system(size: 32, weight: .semibold).monospacedDigit())
                Text(next.title)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                Text("\(next.subtitle) · \(store.countdownText(next.date))")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            } else {
                Text(store.clockText(store.now))
                    .font(.system(size: 32, weight: .semibold).monospacedDigit())
                Text("Nothing scheduled")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(width: 268, height: 118, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(nsColor: .windowBackgroundColor).opacity(0.97))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(alerting ? Color.orange.opacity(0.55) : Color.white.opacity(0.10), lineWidth: 1)
        )
    }
}
