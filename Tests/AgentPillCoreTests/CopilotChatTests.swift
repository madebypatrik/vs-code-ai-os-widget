import SQLite3
import XCTest
@testable import AgentPillCore

final class CopilotChatTests: XCTestCase {
    private let home = "/Users/dev"
    private let id = "8f2c1a4e-0b7d-4c5e-9a31-2d6f0e8b7c11"
    private let t0 = Date(timeIntervalSince1970: 1_000_000)

    // MARK: - Transcript paths

    func testLocalChatFromVSCodeTranscript() throws {
        let path = "/Users/dev/Library/Application Support/Code/User/workspaceStorage/abc123/GitHub.copilot-chat/transcripts/\(id).jsonl"
        let chat = try XCTUnwrap(CopilotChat(transcriptPath: path, home: home))
        XCTAssertEqual(chat.kind, .local)
        XCTAssertEqual(chat.sessionId, id)
        XCTAssertEqual(chat.titleFile, "/Users/dev/Library/Application Support/Code/User/workspaceStorage/abc123/state.vscdb")
    }

    func testCLIChatFromSessionState() throws {
        let chat = try XCTUnwrap(CopilotChat(transcriptPath: "/Users/dev/.copilot/session-state/\(id)/events.jsonl", home: home))
        XCTAssertEqual(chat.kind, .cli)
        XCTAssertEqual(chat.sessionId, id)
        XCTAssertEqual(chat.titleFile, "/Users/dev/.copilot/session-state/\(id)/workspace.yaml")
    }

    func testRejectsOtherPaths() {
        let bad = [
            "/Users/dev/.ssh/id_ed25519",
            "/Users/dev/.copilot/session-state/../secrets/events.jsonl",
            "/Users/dev/Library/Application Support/Code/User/workspaceStorage/abc/other/transcripts/\(id).jsonl",
            "/Users/dev/Library/Application Support/Code/User/workspaceStorage/abc/GitHub.copilot-chat/transcripts/a b.jsonl",
            "",
        ]
        for path in bad { XCTAssertNil(CopilotChat(transcriptPath: path, home: home), path) }
    }

    func testOpenURL() {
        let chat = CopilotChat(kind: .cli, sessionId: id, titleFile: "")
        XCTAssertEqual(chat.openURL?.absoluteString,
                       "vscode://madebypatrik.agentpill-opener/open?kind=cli&session=\(id)")
        XCTAssertNil(CopilotChat(kind: .local, sessionId: "a&b", titleFile: "").openURL)
    }

    // MARK: - Titles

    func testTitleFromWorkspaceYAML() {
        XCTAssertEqual(CopilotChat.title(fromWorkspaceYAML: "id: x\ncwd: /Users/dev/projects/my-app\nname: Fix login bug\nuser_named: true\n"),
                       "Fix login bug")
        XCTAssertEqual(CopilotChat.title(fromWorkspaceYAML: "name: \"Fix: \\\"login\\\"\"\n"), "Fix: \"login\"")
        XCTAssertEqual(CopilotChat.title(fromWorkspaceYAML: "name: 'It''s done'\n"), "It's done")
        XCTAssertNil(CopilotChat.title(fromWorkspaceYAML: "id: x\nname:   \n"))
        XCTAssertNil(CopilotChat.title(fromWorkspaceYAML: "id: x\n"))
    }

    func testTitleFromIndexJSON() {
        let json = Data("{\"version\":1,\"entries\":{\"\(id)\":{\"sessionId\":\"\(id)\",\"title\":\"Fix login\\nbug\"}}}".utf8)
        XCTAssertEqual(CopilotChat.title(fromIndexJSON: json, sessionId: id), "Fix login bug")
        XCTAssertNil(CopilotChat.title(fromIndexJSON: json, sessionId: "other"))
        XCTAssertNil(CopilotChat.title(fromIndexJSON: Data("nope".utf8), sessionId: id))
    }

    // MARK: - Reader

    func testReaderReadsStateDatabaseAndYAML() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let dbPath = dir.appendingPathComponent("state.vscdb").path
        var db: OpaquePointer?
        XCTAssertEqual(sqlite3_open(dbPath, &db), SQLITE_OK)
        let index = "{\"entries\":{\"\(id)\":{\"title\":\"Fix login bug\"}}}"
        let sql = "CREATE TABLE ItemTable (key TEXT UNIQUE ON CONFLICT REPLACE, value BLOB); " +
            "INSERT INTO ItemTable VALUES ('chat.ChatSessionStore.index', '\(index)');"
        XCTAssertEqual(sqlite3_exec(db, sql, nil, nil, nil), SQLITE_OK)
        sqlite3_close(db)

        let yaml = dir.appendingPathComponent("workspace.yaml")
        try Data("id: \(id)\nname: Ny startsida\n".utf8).write(to: yaml)

        let reader = CopilotChatTitleReader()
        let local = await reader.title(for: CopilotChat(kind: .local, sessionId: id, titleFile: dbPath))
        XCTAssertEqual(local, "Fix login bug")
        let cli = await reader.title(for: CopilotChat(kind: .cli, sessionId: id, titleFile: yaml.path))
        XCTAssertEqual(cli, "Ny startsida")
        let missing = await reader.title(for: CopilotChat(kind: .cli, sessionId: id, titleFile: dir.appendingPathComponent("nope.yaml").path))
        XCTAssertNil(missing)
    }

    // MARK: - Session and state machine

    func testDecodesTranscriptPath() throws {
        let json = #"{"hook_event_name":"Stop","session_id":"abc","cwd":"/x/proj","transcript_path":"/Users/dev/t.jsonl"}"#
        XCTAssertEqual(try HookEvent.decode(Data(json.utf8)).transcriptPath, "/Users/dev/t.jsonl")
    }

    func testDisplayAndFullName() {
        var session = Session(id: "s1", cwd: "/Users/dev/projects/my-app/.claude/worktrees/brave-otter", stateSince: t0, lastEventAt: t0)
        XCTAssertEqual(session.displayName, "my-app")
        session.title = "Fix login bug"
        XCTAssertEqual(session.displayName, "Fix login bug")
        XCTAssertEqual(session.fullName, "Fix login bug · my-app")
    }

    func testStateMachineKeepsTranscriptPathAndTitle() {
        var machine = StateMachine()
        let path = "/Users/dev/.copilot/session-state/s1/events.jsonl"
        machine.handle(HookEvent(eventName: "UserPromptSubmit", sessionId: "s1", cwd: "/Users/dev/projects/my-app",
                                 transcriptPath: path), now: t0)
        XCTAssertEqual(machine.sessions["s1"]?.transcriptPath, path)
        XCTAssertTrue(machine.setTitle("Fix login bug", for: "s1"))
        XCTAssertFalse(machine.setTitle("Fix login bug", for: "s1"))
        XCTAssertFalse(machine.setTitle("x", for: "missing"))

        // A subagent's tool call is forwarded to the parent without replacing its transcript.
        machine.handle(HookEvent(eventName: "PreToolUse", sessionId: "sub", toolName: "Read", parentSessionId: "s1",
                                 transcriptPath: "/Users/dev/other.jsonl"), now: t0)
        XCTAssertEqual(machine.sessions["s1"]?.transcriptPath, path)
        XCTAssertEqual(machine.sessions["s1"]?.title, "Fix login bug")
    }
}
