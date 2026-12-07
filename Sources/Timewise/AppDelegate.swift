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

        let defaults = UserDefaults.standard
        if !defaults.bool(forKey: "didLaunchBefore") {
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
                contentRect: NSRect(x: 0, y: 0, width: 880, height: 580),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false
            )
            window.title = "Timewise"
            window.minSize = NSSize(width: 720, height: 460)
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            let host = NSHostingController(rootView: RootView(store: store, ui: ui))
            window.contentViewController = host
            mainWindow = window
        }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        mainWindow?.makeKeyAndOrderFront(nil)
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
        if !visible {
            NSApp.setActivationPolicy(.accessory)
        }
    }
}
