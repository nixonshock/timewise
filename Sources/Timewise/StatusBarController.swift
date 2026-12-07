import AppKit
import SwiftUI

final class StatusBarController: NSObject, NSPopoverDelegate {
    static let shared = StatusBarController()

    private var store: ClockStore?
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var lastTitle = ""
    private var timer: Timer?
    private var localMonitor: Any?
    private var globalMonitor: Any?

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

        let pop = NSPopover()
        pop.behavior = .transient
        pop.animates = false
        pop.delegate = self
        pop.contentViewController = NSHostingController(rootView: PanelView(store: store))
        popover = pop

        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            self?.refreshTitle()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        refreshTitle()
    }

    func refreshTitle() {
        guard let button = statusItem?.button, let store = store else { return }
        let title = store.menuBarTitle()
        if title != lastTitle {
            button.title = title
            lastTitle = title
        }
    }

    @objc private func handleClick(_ sender: Any?) {
        if NSApp.currentEvent?.type == .rightMouseUp {
            AppDelegate.shared.showSettingsAction()
            return
        }
        togglePopover()
    }

    func togglePopover() {
        guard let pop = popover, let button = statusItem?.button else { return }
        if pop.isShown {
            pop.performClose(nil)
        } else {
            pop.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    func closePopover() {
        popover?.performClose(nil)
    }

    // MARK: - Outside-click handling

    func popoverDidShow(_ notification: Notification) {
        installMonitors()
    }

    func popoverDidClose(_ notification: Notification) {
        removeMonitors()
    }

    private func installMonitors() {
        removeMonitors()
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self = self, let pop = self.popover, pop.isShown else { return event }
            let point = NSEvent.mouseLocation
            if let frame = pop.contentViewController?.view.window?.frame, frame.contains(point) {
                return event
            }
            if let button = self.statusItem?.button, let frame = button.window?.frame, frame.contains(point) {
                return event
            }
            pop.performClose(nil)
            return event
        }
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self = self, let pop = self.popover, pop.isShown else { return }
            pop.performClose(nil)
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
    }
}
