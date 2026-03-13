# Sideline

**Don't switch terminals. Just know what's happening.**

Sideline is a macOS menu bar app that monitors your AI coding agent sessions across terminal tabs. It shows you what each session is doing, pings you when one needs attention, and never touches your workflow.

## Features

- **Menu bar dashboard** — See all active agent sessions at a glance
- **Three statuses** — `working` | `needs input` | `done`
- **Native notifications** — Get pinged when a session needs you, click to focus the terminal
- **Read-only** — Observes your sessions, never interferes
- **Plugin architecture** — Claude Code support first, more agents coming

## Why Sideline?

Every other tool in this space tries to *become* your terminal. Sideline doesn't. You keep your tabs, your workflow, your setup. Sideline just watches from the side and lets you know when something needs your attention.

## Supported Agents

- [x] Claude Code (`~/.claude/`)
- [ ] Aider (planned)
- [ ] Codex CLI (planned)
- [ ] Gemini CLI (planned)

## Installation

> Coming soon — Homebrew cask and GitHub Releases

## Development

Requires Xcode 15+ and macOS 14+.

```bash
# Clone
git clone https://github.com/NicoDeGiacomo/sideline.git
cd sideline

# Open in Xcode
open Sideline.xcodeproj

# Or build from command line
xcodebuild -scheme Sideline -configuration Debug build

# Run tests
swift test
```

## Architecture

See [ARCHITECTURE.md](ARCHITECTURE.md) for the full technical design.

## License

MIT
