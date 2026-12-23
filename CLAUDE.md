# Claude Agent Rules

AgentPill is a macOS menu bar app (Swift 6, SwiftPM, macOS 14+) that shows when the GitHub Copilot agent in VS Code waits for the user. It receives VS Code hook events on `127.0.0.1:47823`. The sibling app ClaudePill lives in [claude-ai-os-widget](https://github.com/madebypatrik/claude-ai-os-widget) and shares the same design; keep shared behavior in sync when changing one of them.

## Commands

| Task | Command |
|---|---|
| Build | `swift build` |
| Test | `swift test` |
| Build the .app | `scripts/build-app.sh` (add `--dmg` for a disk image) |
| Install locally | `scripts/install.sh` (builds, copies to `/Applications`, login item, hooks) |
| Regenerate icon | `scripts/make-icon.sh` |
| Render UI previews | `.build/debug/AgentPill --render-previews <dir>` |
| Send a fake event | `scripts/send-test-event.sh approval` |

## Files outside the repo that the app touches

| Path | Written by | Purpose |
|---|---|---|
| `~/.agentpill/report.sh` | `--install-hooks` | Forwards hook payloads to the app |
| `~/.copilot/hooks/agentpill.json` | `--install-hooks` | Registers the hooks in VS Code |
| `/Applications/AgentPill.app` | `scripts/install.sh` | Installed app |
| `~/.vscode/extensions/madebypatrik.agentpill-opener-*` | `scripts/install.sh` | AgentPill Opener: opens a chat from `vscode://madebypatrik.agentpill-opener/open` |
| `…/Code/User/workspaceStorage/*/state.vscdb` | VS Code (read only) | Chat names (`chat.ChatSessionStore.index`) |
| `~/.copilot/session-state/*/workspace.yaml` | Copilot CLI (read only) | Chat names (`name:`) |

## Rules

- **This repository is public.** Everything committed (code, tests, fixtures, README, commit messages, PR text, screenshots, promo files) can be read by anyone. Before every commit, check the diff for personal or sensitive data. Keep local logs, rendered previews and debug output out of the repo.
- Never reveal anything about the developer's machine: no real home or absolute paths (`/Users/<name>`, `/private/…`, `/var/folders/…`, temp or scratchpad paths), usernames, hostnames, local network IPs, `file://` links, or links to private dashboards, sessions or artifacts. Only `127.0.0.1` and placeholder paths such as `/Users/dev/projects/my-app` may appear. Use `~` for paths in the user's home in docs and scripts.
- Only link to public pages (the project's own GitHub repos, shields.io badges, official docs). Never paste links copied from a local tool, chat or log.
- Run `swift test` before every commit. All tests must pass.
- `report.sh` must never write to stdout and must always exit 0. Hook output can reach the agent.
- The event server must stay bound to `127.0.0.1` and keep rejecting requests that carry an `Origin` header.
- Title files are only found through `CopilotChat(transcriptPath:home:)`, which accepts known Copilot paths only. Read nothing from them but the title.
- The opener extension must only accept `kind=local|cli` and an id matching `^[A-Za-z0-9-]{1,64}$`.
- Keep `AgentPillCore` free of AppKit and SwiftUI so the state machine stays unit-testable. Time is always passed in.
- Never commit personal data: no real home paths, client or project names, emails or tokens. Fixtures and previews use `/Users/dev/projects/my-app`.
- Never commit `.build/`, `build/` or `.env*` files.
- UI strings are Swedish; README and code comments are English.
- Use the git skills in `.claude/skills/` for branches, commits, pushes and PRs. Show commit messages and PRs for review before creating them.
