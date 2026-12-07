import Foundation

final class LoginItem {
    static let shared = LoginItem()

    let bundleID = "com.nixonshock.Timewise"

    private var agentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
            .appendingPathComponent("com.nixonshock.Timewise.plist")
    }

    var isEnabled: Bool {
        FileManager.default.fileExists(atPath: agentURL.path)
    }

    func setEnabled(_ enabled: Bool) {
        if enabled {
            write()
        } else {
            try? FileManager.default.removeItem(at: agentURL)
        }
    }

    /// The agent stores an absolute path, so rewrite it on every launch while it exists.
    func refreshIfInstalled() {
        if isEnabled { write() }
    }

    private func write() {
        let appPath = Bundle.main.bundleURL.path
        let plist: [String: Any] = [
            "Label": bundleID,
            "ProgramArguments": ["/usr/bin/open", "-a", appPath],
            "RunAtLoad": true,
            "LimitLoadToSessionType": "Aqua"
        ]
        let fm = FileManager.default
        let dir = agentURL.deletingLastPathComponent()
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true, attributes: nil)
        if let data = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0) {
            try? data.write(to: agentURL, options: .atomic)
        }
    }
}
