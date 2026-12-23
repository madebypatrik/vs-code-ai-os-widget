import Foundation

/// Per-session agent state. Raw values encode urgency, so `max()` gives the most urgent state.
public enum AgentState: Int, Comparable, Sendable, CaseIterable {
    /// `replied`: the agent sent a message (Stop) but may keep working. It becomes `yourTurn`
    /// only if nothing else happens within the reply grace period.
    case idle, working, toolPending, replied, yourTurn, needsApproval

    public static func < (lhs: AgentState, rhs: AgentState) -> Bool { lhs.rawValue < rhs.rawValue }

    /// What the UI shows: `toolPending` looks like `working` until the approval timer fires.
    public var displayState: AgentState { self == .toolPending ? .working : self }

    /// True for states that need the user (card auto-expands, notification is sent).
    public var needsAttention: Bool { self == .needsApproval || self == .yourTurn }
}

public struct Session: Identifiable, Equatable, Sendable {
    public let id: String
    public var cwd: String
    public var projectName: String
    /// Chat name (VS Code's chat title or the Copilot CLI session name). Nil until it has been read.
    public var title: String?
    /// Transcript from the hook payload (`transcript_path`), used to find the chat and its title.
    public var transcriptPath: String?
    public var state: AgentState
    public var pendingTool: ToolSummary?
    /// When the current (displayed) state started. Kept from PreToolUse when escalating to
    /// `needsApproval`, so the card shows the full waiting time.
    public var stateSince: Date
    public var lastEventAt: Date
    /// When a `toolPending` session escalates to `needsApproval`. Nil for auto-approved tools.
    public var approvalDeadline: Date?
    /// Number of PreToolUse events without a matching PostToolUse (parallel tool calls).
    public var pendingToolCount: Int
    /// When a `replied` session becomes `yourTurn`. Nil in other states.
    public var yourTurnDeadline: Date?
    /// The agent sent a message during this turn and then kept working. Cleared by a new
    /// prompt and when the turn really ends (`yourTurn`).
    public var hasInterimReply: Bool
    /// Subagents of this chat that have not stopped yet: agent id → when it was last heard from.
    /// Copilot can run agents in the background (`task` with `mode: "background"`); they keep
    /// working after the chat's own turn has ended.
    public var backgroundAgents: [String: Date] = [:]

    /// True while one of the chat's subagents is still running.
    public var hasBackgroundJob: Bool { !backgroundAgents.isEmpty }

    /// The background marker only means something when the agent itself is not working.
    public var showsBackgroundJob: Bool {
        hasBackgroundJob && (state == .yourTurn || state == .idle || state == .replied)
    }

    /// When the user closed the session's row. The session is still tracked but not shown until
    /// it needs the user again (see `StateMachine.dismiss`). Nil = shown.
    public var dismissedAt: Date?

    /// When the user put the session aside. A paused session is listed separately, stays silent
    /// and never expires, until the user resumes it or sends it a new prompt.
    public var pausedAt: Date?

    public init(
        id: String,
        cwd: String,
        state: AgentState = .idle,
        pendingTool: ToolSummary? = nil,
        stateSince: Date,
        lastEventAt: Date,
        approvalDeadline: Date? = nil,
        pendingToolCount: Int = 0,
        yourTurnDeadline: Date? = nil,
        hasInterimReply: Bool = false
    ) {
        self.id = id
        self.cwd = cwd
        self.projectName = Session.projectName(for: cwd)
        self.state = state
        self.pendingTool = pendingTool
        self.stateSince = stateSince
        self.lastEventAt = lastEventAt
        self.approvalDeadline = approvalDeadline
        self.pendingToolCount = pendingToolCount
        self.yourTurnDeadline = yourTurnDeadline
        self.hasInterimReply = hasInterimReply
    }

    /// Main label: the chat name, or the project folder when the chat has no name yet.
    public var displayName: String { title ?? projectName }

    /// "Chat name · project" when the chat has a name, otherwise just the project.
    public var fullName: String { title.map { "\($0) · \(projectName)" } ?? projectName }

    /// Folder name of `cwd`. Worktrees (`<repo>/.claude/worktrees/<name>`) are named after the repo.
    public static func projectName(for cwd: String) -> String {
        guard !cwd.isEmpty else { return "Okänt projekt" }
        var path = cwd
        if let range = path.range(of: "/.claude/worktrees/") { path = String(path[..<range.lowerBound]) }
        let name = URL(fileURLWithPath: path).lastPathComponent
        return name.isEmpty || name == "/" ? cwd : name
    }
}
