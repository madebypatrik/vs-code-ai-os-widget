import AppKit

/// Brings the terminal (Warp, falling back to Terminal.app) to the front.
@MainActor
enum TerminalLauncher {
    static let bundleIdentifiers = ["dev.warp.Warp-Stable", "dev.warp.Warp-Preview", "com.apple.Terminal"]

    static var appURL: URL? {
        for id in bundleIdentifiers {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) { return url }
        }
        return nil
    }

    /// Activates the terminal's existing window. Never opens a new tab or window; the
    /// terminal is only launched if it isn't running.
    static func open() {
        for id in bundleIdentifiers {
            if let running = NSRunningApplication.runningApplications(withBundleIdentifier: id).first {
                running.activate()
                return
            }
        }
        guard let url = appURL else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}
