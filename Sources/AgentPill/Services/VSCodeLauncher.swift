import AgentPillCore
import AppKit

/// Opens / focuses VS Code's Agents window via the `code` CLI.
@MainActor
enum VSCodeLauncher {
    static let bundleIdentifiers = ["com.microsoft.VSCode", "com.microsoft.VSCodeInsiders", "com.vscodium"]

    static func isVSCode(_ app: NSRunningApplication?) -> Bool {
        guard let id = app?.bundleIdentifier else { return false }
        return bundleIdentifiers.contains(id)
    }

    static var isFrontmost: Bool { isVSCode(NSWorkspace.shared.frontmostApplication) }

    static var appURL: URL? {
        for id in bundleIdentifiers {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) { return url }
        }
        return nil
    }

    /// `code` CLI: common install locations, then inside the app bundle.
    static let codeCLI: URL? = {
        var candidates = ["/usr/local/bin/code", "/opt/homebrew/bin/code"]
        if let app = appURL {
            candidates.append(app.appendingPathComponent("Contents/Resources/app/bin/code").path)
        }
        return candidates
            .map { URL(fileURLWithPath: $0) }
            .first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }()

    /// Opens the exact chat through the AgentPill Opener extension when it is installed and the
    /// chat is known. Local chats belong to a workspace, so its window is focused first (the link
    /// goes to the last active window). Everything else falls back to `open(cwd:)`.
    static func open(chat: CopilotChat?, cwd: String?) {
        guard let chat, let url = chat.openURL, isOpenerInstalled else { return open(cwd: cwd) }
        if chat.kind == .local, let cwd, !cwd.isEmpty, let cli = codeCLI {
            run(cli, arguments: [cwd]) // focuses the window that has the folder open
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { NSWorkspace.shared.open(url) }
        } else {
            NSWorkspace.shared.open(url)
        }
    }

    /// True when the AgentPill Opener extension is installed in VS Code.
    static var isOpenerInstalled: Bool {
        let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".vscode/extensions")
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.contains { $0.hasPrefix("madebypatrik.agentpill-opener-") }
    }

    @discardableResult
    private static func run(_ cli: URL, arguments: [String]) -> Bool {
        let process = Process()
        process.executableURL = cli
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            return true
        } catch {
            NSLog("AgentPill: failed to run code CLI: \(error.localizedDescription)")
            return false
        }
    }

    /// Opens VS Code's Agents window, where the chat sessions live. (`code --agents <folder>` would
    /// start a *new* session, so no folder is passed.)
    static func open(cwd: String?) {
        if let cli = codeCLI, run(cli, arguments: ["--agents"]) { return }
        activateApp()
    }

    private static func activateApp() {
        if let running = NSWorkspace.shared.runningApplications.first(where: { isVSCode($0) }) {
            running.activate()
            return
        }
        guard let url = appURL else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}
