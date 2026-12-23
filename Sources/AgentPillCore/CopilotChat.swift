import Foundation

/// Where a Copilot chat lives, derived from the `transcript_path` of a hook payload.
///
/// - `local`: a chat in VS Code's own Chat view. Transcript:
///   `~/Library/Application Support/Code/User/workspaceStorage/<hash>/GitHub.copilot-chat/transcripts/<id>.jsonl`.
///   Its title is in `<hash>/state.vscdb`, key `chat.ChatSessionStore.index`.
/// - `cli`: a Copilot CLI session (also used by VS Code's Copilot CLI agent). Transcript:
///   `~/.copilot/session-state/<id>/events.jsonl`. Its title is `name:` in `workspace.yaml`.
public struct CopilotChat: Sendable, Equatable {
    public enum Kind: String, Sendable, Equatable { case local, cli }

    public var kind: Kind
    public var sessionId: String
    /// `state.vscdb` (local) or `workspace.yaml` (cli).
    public var titleFile: String

    static let vscodeAppFolders = ["Code", "Code - Insiders", "VSCodium"]
    static let indexKey = "chat.ChatSessionStore.index"

    /// Parses a transcript path. Only paths inside the folders above are accepted, so a payload
    /// cannot make the app open arbitrary files.
    public init?(transcriptPath: String, home: String) {
        guard !transcriptPath.isEmpty else { return nil }
        func resolve(_ path: String) -> String {
            URL(fileURLWithPath: path).standardizedFileURL.resolvingSymlinksInPath().path
        }
        let path = resolve(transcriptPath)
        let parts = path.split(separator: "/", omittingEmptySubsequences: true).map(String.init)

        let cliRoot = resolve(home + "/.copilot/session-state")
        if path.hasPrefix(cliRoot + "/"), parts.count >= 2, parts[parts.count - 1] == "events.jsonl" {
            let id = parts[parts.count - 2]
            guard Self.isValidId(id), path == cliRoot + "/\(id)/events.jsonl" else { return nil }
            self.init(kind: .cli, sessionId: id, titleFile: cliRoot + "/\(id)/workspace.yaml")
            return
        }

        for app in Self.vscodeAppFolders {
            let root = resolve(home + "/Library/Application Support/\(app)/User/workspaceStorage")
            guard path.hasPrefix(root + "/"), path.hasSuffix(".jsonl") else { continue }
            let rest = path.dropFirst(root.count + 1).split(separator: "/").map(String.init)
            // <hash>/GitHub.copilot-chat/transcripts/<id>.jsonl
            guard rest.count == 4, rest[1].lowercased() == "github.copilot-chat", rest[2] == "transcripts",
                  !rest[0].hasPrefix(".")
            else { return nil }
            let id = String(rest[3].dropLast(".jsonl".count)).components(separatedBy: "__vscode-")[0]
            guard Self.isValidId(id) else { return nil }
            self.init(kind: .local, sessionId: id, titleFile: root + "/\(rest[0])/state.vscdb")
            return
        }
        return nil
    }

    public init(kind: Kind, sessionId: String, titleFile: String) {
        self.kind = kind
        self.sessionId = sessionId
        self.titleFile = titleFile
    }

    static func isValidId(_ id: String) -> Bool {
        id.range(of: #"^[A-Za-z0-9-]{1,64}$"#, options: .regularExpression) != nil
    }

    // MARK: - Titles

    /// `name:` from a Copilot CLI `workspace.yaml`.
    public static func title(fromWorkspaceYAML text: String) -> String? {
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) where line.hasPrefix("name:") {
            var value = line.dropFirst("name:".count).trimmingCharacters(in: .whitespaces)
            if value.count >= 2, let first = value.first, first == "\"" || first == "'", value.last == first {
                value = String(value.dropFirst().dropLast())
                if first == "\"" { value = value.replacingOccurrences(of: "\\\"", with: "\"") }
                else { value = value.replacingOccurrences(of: "''", with: "'") }
            }
            return clean(value)
        }
        return nil
    }

    /// `entries[sessionId].title` from VS Code's chat session index (JSON).
    public static func title(fromIndexJSON data: Data, sessionId: String) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let entries = object["entries"] as? [String: Any],
              let entry = entries[sessionId] as? [String: Any]
        else { return nil }
        return clean(entry["title"] as? String)
    }

    static func clean(_ value: String?) -> String? {
        guard let value else { return nil }
        let title = HookEvent.shorten(value, limit: 120)
        return title.isEmpty ? nil : title
    }

    // MARK: - Opening

    /// Link handled by the AgentPill Opener extension in VS Code.
    public var openURL: URL? {
        guard Self.isValidId(sessionId) else { return nil }
        return URL(string: "vscode://madebypatrik.agentpill-opener/open?kind=\(kind.rawValue)&session=\(sessionId)")
    }
}
