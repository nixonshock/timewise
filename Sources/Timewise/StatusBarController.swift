import AppKit
import SwiftUI

/// Borderless drop-down hosted in its own window.
///
/// An `NSPopover` anchors itself to the status item and can end up clipped under
/// the menu bar (header unreachable) and cannot be moved. This window is placed
/// explicitly inside the screen's visible frame instead, so the header is always
/// on screen — and it stays floating above normal windows.
final class PanelWindow: NSPanel {
    init(size: NSSize) {
        super.init(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        animationBehavior = .utilityWindow
        isMovableByWindowBackground = false
        appearance = NSAppearance(named: .darkAqua)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class StatusBarController: NSObject {
    static let shared = StatusBarController()

    private var store: ClockStore?
    private var statusItem: NSStatusItem?
    private var panel: PanelWindow?
    private var lastKey = ""
    private var lastAlpha: CGFloat = 1
    private var blinkOn = true
    private var blinkTimer: Timer?
    private var timer: Timer?
    private var localMonitor: Any?
    private var globalMonitor: Any?
    private var keyMonitor: Any?

    func install(store: ClockStore) {
        self.store = store

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            let image = NSImage(systemSymbolName: "clock", accessibilityDescription: "Timewise")
            image?.isTemplate = true
            button.image = image
            button.imagePosition = .imageLeading
            button.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)
            button.target = self
            button.action = #selector(handleClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        statusItem = item
        panel = makePanel(store: store)
        applyVisibility()

        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            self?.refreshTitle()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        refreshTitle()

        // Twice a second while an alarm or timer is ringing, so the menu bar
        // clock visibly blinks until the alert is dismissed.
        let b = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            let flashing = self.store?.isFlashing(now: Date()) ?? false
            guard flashing else {
                if !self.blinkOn {
                    self.blinkOn = true
                    self.refreshTitle()
                }
                return
            }
            self.blinkOn.toggle()
            self.refreshTitle()
        }
        RunLoop.main.add(b, forMode: .common)
        blinkTimer = b
    }

    private func makePanel(store: ClockStore) -> PanelWindow {
        let host = NSHostingView(rootView: PanelView(store: store))
        let fitting = host.fittingSize
        let size = NSSize(width: 340, height: max(320, fitting.height))
        host.frame = NSRect(origin: .zero, size: size)
        let window = PanelWindow(size: size)
        window.contentView = host
        return window
    }

    func refreshTitle() {
        guard let button = statusItem?.button, let store = store else { return }
        let segments = store.menuBarSegments()
        let flashing = store.isFlashing(now: Date())
        let alpha: CGFloat = (flashing && !blinkOn) ? 0.12 : 1.0

        let key = segments.map { ($0.symbol ?? "") + "|" + $0.text }.joined(separator: "§")
        guard key != lastKey || lastAlpha != alpha else { return }
        lastKey = key
        lastAlpha = alpha

        let color = NSColor.labelColor.withAlphaComponent(alpha)
        let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        let title = NSMutableAttributedString(string: "  ", attributes: [.font: font, .foregroundColor: color])

        for (index, segment) in segments.enumerated() {
            if index > 0 {
                title.append(NSAttributedString(string: "  ", attributes: [.font: font, .foregroundColor: color]))
            }
            if let symbol = segment.symbol, let glyph = tintedSymbol(symbol, color: color) {
                let attachment = NSTextAttachment()
                attachment.image = glyph
                attachment.bounds = NSRect(x: 0, y: -1.5, width: glyph.size.width, height: glyph.size.height)
                title.append(NSAttributedString(attachment: attachment))
                title.append(NSAttributedString(string: " ", attributes: [.font: font, .foregroundColor: color]))
            }
            title.append(NSAttributedString(string: segment.text, attributes: [.font: font, .foregroundColor: color]))
        }

        button.attributedTitle = title
    }

    /// Menu bar images must be baked to a colour: NSTextAttachment does not
    /// tint a template image, and the menu bar changes tone with the wallpaper.
    private func tintedSymbol(_ name: String, color: NSColor) -> NSImage? {
        let config = NSImage.SymbolConfiguration(pointSize: 10, weight: .medium)
        guard let base = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(config) else { return nil }
        let size = base.size
        return NSImage(size: size, flipped: false) { rect in
            base.draw(in: rect)
            color.set()
            rect.fill(using: .sourceAtop)
            return true
        }
    }

    /// The item can be switched off in Settings; the app keeps running either way.
    func applyVisibility() {
        guard let item = statusItem, let store = store else { return }
        item.isVisible = store.menuBarVisible
        if !store.menuBarVisible {
            // With no menu bar item the Dock icon is the only way back in.
            NSApp.setActivationPolicy(.regular)
        }
    }

    // MARK: - Show / hide

    @objc private func handleClick(_ sender: Any?) {
        if NSApp.currentEvent?.type == .rightMouseUp {
            closePopover()
            AppDelegate.shared.showSettingsAction()
            return
        }
        if panel?.isVisible == true {
            closePopover()
        } else {
            showPanel()
        }
    }

    private func statusButtonScreenFrame() -> NSRect? {
        guard let button = statusItem?.button, let window = button.window else { return nil }
        return window.convertToScreen(button.convert(button.bounds, to: nil))
    }

    func showPanel() {
        guard let panel = panel, let anchor = statusButtonScreenFrame() else { return }
        let size = panel.frame.size
        let probe = NSPoint(x: anchor.midX, y: anchor.midY)
        let screen = NSScreen.screens.first { $0.frame.contains(probe) } ?? NSScreen.main

        var x = anchor.midX - size.width / 2
        var y = anchor.minY - size.height - 6
        if let visible = screen?.visibleFrame {
            x = min(max(x, visible.minX + 8), visible.maxX - size.width - 8)
            y = min(max(y, visible.minY + 8), visible.maxY - size.height - 8)
        }
        panel.setFrameOrigin(NSPoint(x: x, y: y))
        panel.orderFrontRegardless()
        panel.makeKey()
        installMonitors()
    }

    func closePopover() {
        panel?.orderOut(nil)
        removeMonitors()
    }

    // MARK: - Dismissal

    private func installMonitors() {
        removeMonitors()
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self = self, let panel = self.panel, panel.isVisible else { return event }
            let point = NSEvent.mouseLocation
            if panel.frame.contains(point) { return event }
            if let anchor = self.statusButtonScreenFrame(), anchor.insetBy(dx: -4, dy: -4).contains(point) {
                return event
            }
            self.closePopover()
            return event
        }
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self = self, let panel = self.panel, panel.isVisible else { return }
            self.closePopover()
        }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self = self, self.panel?.isVisible == true, event.keyCode == 53 else { return event }
            self.closePopover()
            return nil
        }
    }

    private func removeMonitors() {
        if let m = localMonitor {
            NSEvent.removeMonitor(m)
            localMonitor = nil
        }
        if let m = globalMonitor {
            NSEvent.removeMonitor(m)
            globalMonitor = nil
        }
        if let m = keyMonitor {
            NSEvent.removeMonitor(m)
            keyMonitor = nil
        }
    }
}
