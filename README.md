<p align="center"><img src="Resources/AppIcon.png" width="128" alt="AgentPill icon"></p>

# 💊 AgentPill

[![macOS](https://img.shields.io/badge/macOS-14+-black.svg)](https://www.apple.com/macos/)
[![Swift](https://img.shields.io/badge/Swift-6-orange.svg)](https://swift.org)
[![License](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

> **A menu bar pill that tells you when the Copilot agent in VS Code is waiting for you.**

![AgentPill and ClaudePill in action](promo/agentpill-story.gif)

🎬 Full-quality video: [agentpill-story.mp4](promo/agentpill-story.mp4) · short promo: [agentpill-promo.mp4](promo/agentpill-promo.mp4)

## 💡 For Non-Technical Users

**Think of it as a small traffic light for your AI agent, sitting in the menu bar.**

🔍 **The Problem**: You start an agent in VS Code, switch to something else, and come back ten minutes later to find it has been waiting for your approval the whole time.

✨ **The Solution**: AgentPill watches the agent through VS Code's own hooks. The moment it needs you, the pill turns orange and a card drops down saying exactly what it wants to do. One click takes you to the right window.

**Perfect for**: Anyone who runs Copilot agent sessions in VS Code while working on something else.

> 🧡 Using Claude Code? The sibling app **ClaudePill** (repo [`claude-ai-os-widget`](https://github.com/madebypatrik/claude-ai-os-widget)) does the same for Claude Code, in Claude orange. Both can run side by side.

## ⚡ What This Does

- 🔵 **Lives in the menu bar** — a small pill in VS Code blue: a status ring and a timer, nothing more
- 🟠 **Tells you when you're needed** — "Waiting for approval" or "Your turn", with the command the agent wants to run
- 🫧 **Calm reminder** — the card shows for 10 seconds, then the pill keeps breathing softly until you answer
- 🙈 **Stays out of the way** — no card while VS Code is already in front, only the pill
- ⏰ **Snooze** — "Påminn om 5 min" or × hides the card; it comes back if the agent is still waiting
- 🏷️ **Chat names** — each session shows its chat name (the one in VS Code) with the project folder below
- 🪟 **One click to the chat** — opens that exact chat in VS Code (with the AgentPill Opener extension), otherwise the Agents window
- 🔒 **Local only** — no AI, no cloud, nothing leaves your Mac
- 🚀 **Starts at login**

## 🚦 States

| Pill | Meaning |
|------|---------|
| Blue icon only | Nothing running |
| Spinning gray ring · timer | The agent is working |
| 🟠 ring · timer | A tool call is waiting for your approval |
| 🟢 ring · timer | The agent has answered and waits for you |
| 🔵 ring · timer | The agent sent a reply and may keep working |

The timer shows how long the most urgent session has been in its current state. Hover the pill for the state in words.

In the session list, a pulsing green and yellow ring around a session's dot means a background agent started by that chat is still running ("Bakgrundsagent kör"). When the ring goes away, every agent is done and it really is your turn.

The UI is in Swedish.

## 🚀 Quick Start

### What You Need
- macOS 14 (Sonoma) or later
- Xcode command line tools (`xcode-select --install`)
- VS Code with GitHub Copilot agent mode

---

### Option 1 — With Claude Code *(recommended)*

Open [Claude Code](https://claude.ai/claude-code) in a folder of your choice and say:

> *"Clone this repo, build AgentPill and install it"*

Claude runs the build, installs the app and the hooks, and tells you when to restart VS Code.

---

### Option 2 — Without AI

**1. Download and install**
```bash
git clone https://github.com/madebypatrik/vs-code-ai-os-widget.git
cd vs-code-ai-os-widget
scripts/install.sh
```
This builds the app, copies it to `/Applications`, turns on start at login and installs the VS Code hooks.

**2. Restart VS Code completely** *(⌘Q, not just reload)*

Hooks are loaded when the Copilot runtime starts, so a full quit is needed once.

**3. Start an agent session** — the pill in the menu bar follows along.

## 🎬 Day-to-Day Use

- **Left click** the pill to open or close the card
- **Right click** for settings, hooks and quit
- **Öppna terminal** brings the existing Warp (or Terminal.app) window to the front and closes the card
- Click a session row (or its notification) to open that chat in VS Code. Without the AgentPill Opener extension it opens the Agents window
- **Påminn om 5 min** hides the card for 5 minutes, **×** for 2 minutes
- **⏸** on a session row puts it in the **Pausade** list at the bottom of the card, folded away with a count. It stays silent until you take it back (▶) or send it a new prompt, and survives a restart
- **×** on a session row closes only that session; it comes back when you send a new prompt or the agent needs you again

### Try it without VS Code
```bash
scripts/send-test-event.sh approval   # pill turns orange after ~3 s
scripts/send-test-event.sh flow       # the whole flow
curl -s 127.0.0.1:47823/state         # current state as JSON
```

## 🛠️ How It Works

```
VS Code Copilot ──hook──▶ ~/.agentpill/report.sh ──POST──▶ 127.0.0.1:47823 ──▶ AgentPill
```

1. `scripts/install.sh` writes `~/.copilot/hooks/agentpill.json`, which runs `report.sh` on `UserPromptSubmit`, `PreToolUse`, `PostToolUse` and `Stop`.
2. `report.sh` forwards the hook payload to the app on localhost and always exits 0, so it can never block the agent.
3. A pure state machine turns events into states. A tool call that has had no `PostToolUse` after 3 seconds is treated as waiting for approval.
4. `Stop` does not mean "your turn" right away. The agent sometimes sends a message and then keeps working. For 8 seconds (configurable) the pill shows a blue ring ("Svar"). If a tool event arrives in that window, the message was an interim reply: the pill goes back to working. If nothing happens, it becomes "Din tur" and the card and notification appear as before.
5. The chat name comes from the hook's `transcript_path`. VS Code chats: `chat.ChatSessionStore.index` in the workspace's `state.vscdb` (read-only). Copilot CLI chats: `name:` in `~/.copilot/session-state/<id>/workspace.yaml`.
6. Subagents run under their own session id and are folded into the chat that started them. A subagent counts as running from its first event until its own `Stop`, so one started in the background (`task` with `mode: "background"`) keeps a ring on the chat after the chat's turn ends. A subagent silent for 30 minutes is assumed gone.
7. Clicking a session opens `vscode://madebypatrik.agentpill-opener/open?kind=…&session=…`. The small extension in `vscode-extension/` (installed by `scripts/install.sh`) opens that chat.

### Development
```bash
swift test                                          # state machine, hook decoding, HTTP parser
.build/debug/AgentPill --render-previews <dir>      # PNGs of the pill and card in every state
scripts/make-icon.sh                                # regenerate Resources/AppIcon.icns
scripts/build-app.sh --dmg                          # build/AgentPill.app + .dmg
```

| Folder | Contents |
|---|---|
| `Sources/AgentPillCore` | Pure logic: `HookEvent`, `Session`, `StateMachine`, `HTTPRequestParser`, `CopilotChat` |
| `vscode-extension/` | AgentPill Opener, the VS Code extension that opens a chat by id (`scripts/build-vscode-extension.sh` packs it) |
| `Sources/AgentPill/App` | `@main`, `AppDelegate`, `SessionStore`, `AppSettings` |
| `Sources/AgentPill/UI` | Pill, card, panel, status item, onboarding, settings |
| `Sources/AgentPill/Services` | `EventServer`, `FocusWatcher`, `Notifier`, `HookInstaller`, `VSCodeLauncher` |
| `promo/` | The promo videos (HTML source, MP4, GIF) |

## 🔒 Security and Privacy

- No AI and no network beyond localhost. Nothing is sent from your Mac.
- The server listens on `127.0.0.1` only. Requests with an `Origin` header (every browser request) are rejected with 403.
- Any program on your Mac can post an event to the port. That only affects what the pill shows.
- To show chat names the app reads only VS Code's chat index and Copilot CLI's `workspace.yaml`, at paths derived from `transcript_path`. Other paths in a payload are ignored.
- To keep the pause list across restarts, the app stores each paused chat's id, folder, chat name, transcript path and pause time in its own preferences. They are removed when the chat is resumed or removed.
- The AgentPill Opener extension only accepts `kind=local|cli` and a plain session id, and only opens that chat.
- `--install-hooks` writes `~/.agentpill/report.sh` and `~/.copilot/hooks/agentpill.json`. An existing file is backed up to `*.bak` first, and `--uninstall-hooks` restores it.

### Uninstall
```bash
/Applications/AgentPill.app/Contents/MacOS/AgentPill --uninstall-hooks
/Applications/AgentPill.app/Contents/MacOS/AgentPill --unregister-login-item
rm -rf /Applications/AgentPill.app
code --uninstall-extension madebypatrik.agentpill-opener
```

## ⚠️ Known Limitations

- Approval is detected with a 3-second timer, because VS Code has no "waiting for approval" hook. A slow tool can show as waiting for a moment.
- Ad hoc signed: Accessibility permission has to be granted again after each rebuild.
- Opening a chat relies on VS Code's internal chat addresses (`vscode-chat-session://local/…`, `agent-host-session://…`). A VS Code update can change them; the click then opens the chat view instead.
- The first time, VS Code asks whether AgentPill Opener may open the link.

## 🧩 Claude Code Skills

This repo ships with git skills in `.claude/skills/`, and project rules for the agent in [CLAUDE.md](CLAUDE.md). Every skill shows you what it will do and waits for your approval.

| Skill | What it does | Example |
|---|---|---|
| `git-branch` | Creates a `feature/`, `fix/` or `chore/` branch | *"Start a branch for the snooze setting"* |
| `git-commit` | Stages the right files and drafts a commit message for review | *"Commit this"* |
| `git-push` | Pushes the branch and sets the upstream if needed | *"Push it"* |
| `git-pr` | Opens a pull request against `main` with summary and test steps | *"Open a PR"* |
| `git-ship` | Commit, push and PR in one guided flow | *"Ship it"* |

## 🤝 Contributing

Improvements welcome!
1. Fork the repository
2. Create your feature branch
3. Run `swift test`
4. Submit a pull request

## 📄 License

MIT License — free to use and modify. See [LICENSE](LICENSE).

---

⭐ **Star this repo if it saves you from a waiting agent!**

*Built by [@madebypatrik](https://github.com/madebypatrik) - Built with [Claude Code](https://claude.ai/claude-code)*
