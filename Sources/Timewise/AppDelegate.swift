import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static var shared: AppDelegate!

    let store = ClockStore.shared
    let ui = UIState()

    private var mainWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        MainMenu.install()
        LoginItem.shared.refreshIfInstalled()
        Notifier.shared.requestAuthorization()
        store.start()
        StatusBarController.shared.install(store: store)
        DesktopPanelController.shared.install(store: store)

        let defaults = UserDefaults.standard
        if !store.menuBarVisible {
            // Hidden menu bar item at launch — the window is the only entry point.
            showMainWindow()
        } else if !defaults.bool(forKey: "didLaunchBefore") {
            defaults.set(true, forKey: "didLaunchBefore")
            showMainWindow()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.saveNow()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    // MARK: - Windows

    func showMainWindow(section: String? = nil) {
        if let section = section {
            ui.section = section
        }
        if mainWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 900, height: 620),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false
            )
            window.title = "Timewise"
            window.minSize = NSSize(width: 720, height: 460)
            window.isReleasedWhenClosed = false
            window.isMovableByWindowBackground = true
            window.collectionBehavior.insert(.moveToActiveSpace)
            window.delegate = self
            let host = NSHostingController(rootView: RootView(store: store, ui: ui))
            window.contentViewController = host
            // SwiftUI sizes the window to the hosting view's fitting size, which can be
            // larger than the screen and leaves the title bar off-screen (unmovable).
            window.setContentSize(NSSize(width: 900, height: 620))
            position(window)
            mainWindow = window
        }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        mainWindow?.makeKeyAndOrderFront(nil)
    }

    /// Centre on the screen holding the pointer, clamped fully inside its visible frame.
    private func position(_ window: NSWindow) {
        let pointer = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(pointer, $0.frame, false) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame else {
            window.center()
            return
        }
        var frame = window.frame
        frame.size.width = min(frame.width, visible.width - 40)
        frame.size.height = min(frame.height, visible.height - 40)
        frame.origin.x = visible.midX - frame.width / 2
        frame.origin.y = visible.midY - frame.height / 2
        window.setFrame(frame, display: false)
    }

    @objc func showMainWindowAction() {
        showMainWindow()
    }

    @objc func showSettingsAction() {
        showMainWindow(section: "settings")
    }

    @objc func quitAction() {
        NSApp.terminate(nil)
    }

    func windowWillClose(_ notification: Notification) {
        let visible = NSApp.windows.contains { $0.isVisible && $0 != notification.object as? NSWindow }
        if !visible && ClockStore.shared.menuBarVisible {
            NSApp.setActivationPolicy(.accessory)
        }
    }
}
