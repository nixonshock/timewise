import AppKit
import CoreGraphics
import SwiftUI

/// Field diagnostics for the desktop panel. The panel lives outside every
/// window the app normally owns, so when clicks vanish we cannot tell from
/// code whether macOS delivered the event to us, to Finder, or nowhere.
/// Every line goes to `~/Library/Application Support/Timewise/panel-debug.log`.
enum PanelDebug {
    static let url = URL(fileURLWithPath: NSHomeDirectory() + "/Library/Application Support/Timewise/panel-debug.log")

    static func reset() {
        let header = "version \(Bundle.main.infoDictionary?[\"CFBundleShortVersionString\"] as? String ?? \"?\") build \(Bundle.main.infoDictionary?[\"CFBundleVersion\"] as? String ?? \"?\") policy \(NSApp.activationPolicy().rawValue)\n"
        try? header.write(to: url, atomically: true, encoding: .utf8)
    }

    static func log(_ message: String) {
        let line = "\(Date().timeIntervalSince1970.rounded()) \(message)\n"
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: Data(line.utf8))
        } else {
            try? line.write(to: url, atomically: true, encoding: .utf8)
        }
    }
}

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
        // Just below ordinary windows and far above the desktop layer.
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.normalWindow)) - 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        isMovableByWindowBackground = true
        animationBehavior = .none
        appearance = NSAppearance(named: .darkAqua)
        isMovable = true
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown || event.type == .leftMouseUp {
            PanelDebug.log("WINDOW sendEvent type=\(event.type.rawValue) loc=\(event.locationInWindow)")
        }
        super.sendEvent(event)
    }

    override func mouseDown(with event: NSEvent) {
        PanelDebug.log("WINDOW mouseDown passed to window (contentView hitTest returned nil)")
        super.mouseDown(with: event)
    }
}

/// An invisible AppKit view whose only job is to drag the window it lives in.
/// SwiftUI has no window-drag gesture on macOS 13, and the hosting view
/// swallows mouse-down events before AppKit's `isMovableByWindowBackground`
/// can see them — so the panel needs a view that calls `performDrag` itself.
struct DesktopDragArea: NSViewRepresentable {
    final class DraggingView: NSView {
        override func mouseDown(with event: NSEvent) {
            PanelDebug.log("DRAGVIEW mouseDown frame=\(frame) -> performDrag")
            window?.performDrag(with: event)
        }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override var mouseDownCanMoveWindow: Bool { true }
    }

    func makeNSView(context: Context) -> NSView {
        let view = DraggingView()
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

final class DesktopPanelController: NSObject, NSWindowDelegate {
    static let shared = DesktopPanelController()

    private var store: ClockStore?
    private var panel: DesktopPanel?
    private var monitors: [Any] = []

    private let panelSize = NSSize(width: 268, height: 118)
    private let originKey = "desktopPanelOrigin"

    func install(store: ClockStore) {
        self.store = store
        PanelDebug.reset()
        PanelDebug.log("INSTALL screens=\(NSScreen.screens.map { "\($0.frame) vis=\($0.visibleFrame)" })")
        installMonitors()
        applyVisibility()
    }

    /// Local monitor: anything AppKit hands to this app. Global monitor: clicks
    /// going to *other* apps. If a click inside the card's rectangle only shows
    /// up in the global monitor, the window is being bypassed by the system;
    /// if the local monitor fires with no DRAGVIEW line, hit-testing is wrong.
    private func installMonitors() {
        guard monitors.isEmpty else { return }
        if let local = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]) { event in
            PanelDebug.log("LOCAL type=\(event.type.rawValue) window=\(event.window === self.panel ? "PANEL" : (event.window?.title ?? "none")) loc=\(event.locationInWindow)")
            return event
        } {
            monitors.append(local)
        }
        if let global = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown]) { event in
            let point = NSEvent.mouseLocation
            let inside = self.panel?.frame.contains(point) ?? false
            PanelDebug.log("GLOBAL click at \(point) insidePanel=\(inside) panelFrame=\(String(describing: self.panel?.frame))")
        } {
            monitors.append(global)
        }
    }

    func applyVisibility() {
        guard let store = store else { return }
        if store.showDesktopPanel {
            show()
        } else {
            panel?.orderOut(nil)
            PanelDebug.log("ORDER OUT")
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
        if let panel = panel {
            PanelDebug.log("FRONT frame=\(panel.frame) level=\(panel.level.rawValue) visible=\(panel.isVisible) occl=\(panel.occlusionState.rawValue) canKey=\(panel.canBecomeKey) key=\(panel.isKeyWindow) ignores=\(panel.ignoresMouseEvents) alpha=\(panel.alphaValue) content=\(String(describing: panel.contentView))")
        }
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
        PanelDebug.log("MOVED to \(origin)")
    }
}

struct DesktopClockView: View {
    @ObservedObject var store: ClockStore

    var body: some View {
        let alerting = store.isFlashing(now: store.now)
        let blinkOn = Int(store.now.timeIntervalSince1970) % 2 == 0

        return ZStack(alignment: .topLeading) {
            // 1. The drag surface fills the card and sits underneath everything
            //    that does not need clicks.
            DesktopDragArea()
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            // 2. Everything visual ignores hit-testing, so a click anywhere on
            //    the card reaches the drag surface instead of SwiftUI.
            content(alerting: alerting, blinkOn: blinkOn)
                .allowsHitTesting(false)

            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(alerting ? Color.orange.opacity(0.55) : Color.white.opacity(0.10), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .frame(width: 268, height: 118)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(nsColor: .windowBackgroundColor).opacity(0.97))
                .allowsHitTesting(false)
        )
        // 3. The only real controls sit above the drag surface.
        .overlay(alignment: .topTrailing) {
            if alerting {
                Button {
                    PanelDebug.log("DISMISS tapped")
                    store.dismissFlash()
                } label: {
                    Text("Dismiss")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.orange.opacity(0.18)))
                        .opacity(blinkOn ? 1 : 0.45)
                }
                .buttonStyle(.plain)
                .padding(.top, 9)
                .padding(.trailing, 10)
                .help("Dismiss the alert")
            } else {
                Button {
                    PanelDebug.log("ARROW tapped")
                    AppDelegate.shared.showMainWindow()
                } label: {
                    Image(systemName: "arrow.up.forward.square")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .frame(width: 20, height: 18)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.top, 6)
                .padding(.trailing, 8)
                .help("Open Timewise")
            }
        }
    }

    @ViewBuilder
    private func content(alerting: Bool, blinkOn: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(alerting ? "ALARM" : "NEXT UP")
                    .font(.system(size: 9, weight: .semibold))
                    .kerning(0.7)
                    .foregroundColor(alerting ? .orange : .secondary)
                Spacer()
            }

            if alerting, let alert = store.flash {
                Text(alert.title)
                    .font(.system(size: 19, weight: .semibold))
                    .lineLimit(2)
                    .foregroundColor(.orange)
                    .opacity(blinkOn ? 1 : 0.30)
                    .padding(.trailing, 64)
                Spacer(minLength: 2)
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
    }
}
