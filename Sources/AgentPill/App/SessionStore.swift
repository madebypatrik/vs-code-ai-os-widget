import AgentPillCore
import Foundation
import Observation

/// Observable wrapper around `StateMachine` that drives timers and publishes transitions.
@MainActor
@Observable
final class SessionStore {
    private(set) var machine: StateMachine
    /// Updated every second so elapsed-time labels refresh.
    private(set) var now = Date()

    @ObservationIgnored var onTransitions: (([StateTransition]) -> Void)?
    @ObservationIgnored var onTick: ((Date) -> Void)?
    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private let titleReader = CopilotChatTitleReader()
    @ObservationIgnored private let home = FileManager.default.homeDirectoryForCurrentUser.path

    init(settings: AppSettings) {
        self.settings = settings
        machine = StateMachine(config: settings.stateMachineConfig)
        machine.restore(settings.pausedSessions)
    }

    var sessions: [Session] { machine.orderedSessions }
    var attentionSessions: [Session] { machine.attentionSessions }
    var aggregateState: AgentState { machine.aggregateState }
    /// The agent sent a message that is not "your turn" (menu bar shows a speech bubble).
    var hasReply: Bool { machine.hasReply }

    func start() {
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common) // keep ticking while menus are open
        self.timer = timer
    }

    func ingest(_ event: HookEvent) {
        syncConfig()
        now = Date()
        publish(machine.handle(event, now: now))
        refreshTitle(sessionId: machine.parentOf[event.sessionId] ?? event.sessionId)
        savePaused() // a new prompt takes a session out of the pause list
    }

    /// The chat for a session, if its transcript is a known Copilot transcript.
    func chat(for session: Session) -> CopilotChat? {
        session.transcriptPath.flatMap { CopilotChat(transcriptPath: $0, home: home) }
    }

    /// Reads the chat name in the background; titles change when a chat is renamed.
    private func refreshTitle(sessionId: String) {
        guard let session = machine.sessions[sessionId], let chat = chat(for: session) else { return }
        let reader = titleReader
        Task { [weak self] in
            guard let title = await reader.title(for: chat) else { return }
            self?.machine.setTitle(title, for: sessionId)
        }
    }

    /// Previews: sets a chat name directly.
    func debugSetTitle(_ title: String, for sessionId: String) {
        machine.setTitle(title, for: sessionId)
    }

    /// Previews: starts a background subagent under `sessionId`.
    func debugStartBackgroundAgent(for sessionId: String) {
        machine.handle(HookEvent(eventName: "PreToolUse", sessionId: "\(sessionId)-agent", toolName: "grep",
                                 parentSessionId: sessionId), now: now)
    }

    func dockBadgeAppeared() {
        now = Date()
        publish(machine.dockBadgeAppeared(now: now))
    }

    var pausedSessions: [Session] { machine.pausedSessions }

    /// Puts a session in the pause list.
    func pause(_ sessionId: String) {
        now = Date()
        if let transition = machine.pause(sessionId: sessionId, now: now) { publish([transition]) }
        savePaused()
    }

    func resume(_ sessionId: String) {
        now = Date()
        machine.resume(sessionId: sessionId, now: now)
        savePaused()
    }

    private func savePaused() {
        let paused = machine.pausedSnapshot
        if paused != settings.pausedSessions { settings.pausedSessions = paused }
    }

    /// × on a session row: hides it until it needs the user again.
    func dismiss(_ sessionId: String) {
        now = Date()
        if let transition = machine.dismiss(sessionId: sessionId, now: now) { publish([transition]) }
    }

    func remove(_ sessionId: String) {
        if let transition = machine.remove(sessionId: sessionId) { publish([transition]) }
        savePaused()
    }

    /// Previews/debug: pretend `seconds` have passed (runs timers).
    func debugAdvance(by seconds: TimeInterval) {
        now = Date().addingTimeInterval(seconds)
        publish(machine.tick(now: now))
    }

    /// JSON snapshot for `GET /state` (debugging, local only). Tool details are omitted.
    func stateJSON() -> String {
        let sessions = machine.orderedSessions.map { s -> [String: Any] in
            ["id": s.id, "project": s.projectName, "title": s.title ?? NSNull(), "state": "\(s.state)",
             "tool": s.pendingTool?.name ?? NSNull(), "backgroundAgents": s.backgroundAgents.count,
             "since": Int(now.timeIntervalSince(s.stateSince))]
        }
        let object: [String: Any] = ["aggregate": "\(machine.aggregateState.displayState)", "sessions": sessions]
        let data = (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])) ?? Data()
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    private func tick() {
        syncConfig()
        now = Date()
        publish(machine.tick(now: now))
        onTick?(now)
    }

    private func syncConfig() {
        let config = settings.stateMachineConfig
        if machine.config != config { machine.config = config }
    }

    private func publish(_ transitions: [StateTransition]) {
        guard !transitions.isEmpty else { return }
        onTransitions?(transitions)
    }
}
