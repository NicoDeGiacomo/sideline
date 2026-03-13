# Sideline — Architecture Plan

## Context

Developers running multiple AI coding agent sessions across terminal tabs lose track of which sessions need attention, what each is working on, and which are done. Existing tools (claude-squad, cmux, etc.) solve this by *replacing* the terminal workflow. Sideline takes the opposite approach: a read-only macOS menu bar app that observes sessions without interfering.

**Motto: "Don't switch terminals. Just know what's happening."**

## Product Scope

- macOS menu bar app (native Swift/SwiftUI)
- Scans running agent sessions on the local machine
- Three statuses: `working` | `needs input` | `done`
- Native macOS notifications on status change
- One-line summary of what each session is doing
- Plugin architecture for multi-agent support (Claude Code first, then Aider, Codex, etc.)
- Open source (MIT license)

## Data Model Discovery (Claude Code)

### Session Data Sources on Disk

| Source | Path | Contents |
|--------|------|----------|
| **Transcripts** | `~/.claude/projects/<project-path>/<session-id>.jsonl` | Full conversation: user/assistant/system/progress messages |
| **Session Meta** | `~/.claude/usage-data/session-meta/<session-id>.json` | `project_path`, `start_time`, `first_prompt`, token counts |
| **Facets** | `~/.claude/usage-data/facets/<session-id>.json` | `brief_summary`, `underlying_goal`, `outcome` |
| **History** | `~/.claude/history.jsonl` | Command history with `project`, `sessionId`, `timestamp` |
| **Subagents** | `~/.claude/projects/<project-path>/<session-id>/subagents/` | Subagent transcripts + `.meta.json` |

### JSONL Message Schema (key fields)

```
type:        "user" | "assistant" | "system" | "progress" | "file-history-snapshot"
sessionId:   UUID
cwd:         working directory
gitBranch:   current branch
timestamp:   ISO 8601
message:     { role, content, stop_reason, model }  // for user/assistant
subtype:     "turn_duration"                         // for system
data:        { message }                             // for progress
```

### State Detection Logic

| State | How to detect |
|-------|---------------|
| **Working** | JSONL mtime < 10s ago AND (last assistant `stop_reason: null` OR recent `progress` messages) |
| **Needs Input** | Last message is `assistant` with `stop_reason: "end_turn"` AND Claude process still running for this session |
| **Done** | Claude process for this session is no longer running |

### Process Detection

- `pgrep -la claude` returns PIDs of running Claude Code processes
- `ps aux` shows terminal (tty column) for each process — maps to terminal tabs
- Each process's cwd can be read via `lsof -p <pid> -Fn` to match to project

## Architecture

### Tech Stack

**Swift + SwiftUI** — Native macOS menu bar app

Why Swift over Electron/Tauri:
- True native macOS notifications (not web shims)
- Menu bar apps are a first-class SwiftUI pattern
- ~10MB binary vs 100MB+ Electron
- FSEvents API for efficient file watching (no polling)
- Runs as a lightweight background process
- No runtime dependencies

### Component Architecture

```
┌─────────────────────────────────────────────┐
│                  SidelineApp                │
│              (SwiftUI App, menu bar)        │
├─────────────────────────────────────────────┤
│                                             │
│  ┌──────────────┐    ┌───────────────────┐  │
│  │  MenuBarView │    │ NotificationMgr   │  │
│  │  - session   │    │ - state changes   │  │
│  │    list      │    │ - macOS native    │  │
│  │  - status    │    │ - DND aware       │  │
│  │    badges    │    └───────────────────┘  │
│  └──────┬───────┘                           │
│         │                                   │
│  ┌──────┴───────────────────────────────┐   │
│  │         SessionManager               │   │
│  │  - aggregates all agent plugins      │   │
│  │  - tracks state transitions          │   │
│  │  - emits notifications               │   │
│  └──────┬───────────────────────────────┘   │
│         │                                   │
│  ┌──────┴───────────────────────────────┐   │
│  │        AgentPlugin (protocol)        │   │
│  │  - discoverSessions() -> [Session]   │   │
│  │  - getStatus(Session) -> Status      │   │
│  │  - getSummary(Session) -> String     │   │
│  └──────┬───────────────────────────────┘   │
│         │                                   │
│  ┌──────┴──────┐  ┌────────┐  ┌──────────┐  │
│  │ ClaudeCode  │  │ Aider  │  │  Codex   │  │
│  │   Plugin    │  │ Plugin │  │  Plugin  │  │
│  │  (v1 MVP)   │  │ (v2)   │  │  (v2)    │  │
│  └─────────────┘  └────────┘  └──────────┘  │
└─────────────────────────────────────────────┘
```

### Key Components

#### 1. `AgentPlugin` Protocol
```swift
protocol AgentPlugin {
    var agentName: String { get }
    func discoverSessions() -> [AgentSession]
    func getStatus(for session: AgentSession) -> SessionStatus
    func getSummary(for session: AgentSession) -> String
}
```

#### 2. `ClaudeCodePlugin`
- Uses **FSEvents** to watch `~/.claude/projects/` for JSONL file changes (no polling)
- Reads last N lines of JSONL to determine state
- Reads `usage-data/facets/<id>.json` for `brief_summary`
- Falls back to `first_prompt` from session-meta if no facet exists yet
- Checks running processes to confirm session is alive

#### 3. `SessionManager`
- Holds `[AgentSession]` as `@Published` state
- Detects state transitions and fires notifications
- Deduplicates: one notification per transition, not per poll

#### 4. `MenuBarView`
- Menu bar icon: simple dot/circle indicator
  - Green: all sessions working or done
  - Orange: one or more sessions need input
- Dropdown: list of active sessions
  - Each row: `[status icon] [project/branch] — [summary]`
  - Click: read-only information display
- Done sessions stay in the list with a "done" badge until user dismisses them
- Footer: "Sideline — watching N sessions"

#### 5. `NotificationManager`
- Uses `UNUserNotificationCenter`
- Fires on: `working -> needsInput` transition
- Optionally fires on: `working -> done` transition
- Clicking notification focuses the correct terminal tab via AppleScript/Accessibility APIs
- Groups notifications by agent type
- Respects macOS Focus/DND settings

### Data Flow

```
FSEvents (file change)
    │
    ▼
ClaudeCodePlugin.discoverSessions()
    │ reads ~/.claude/projects/*/*.jsonl (tail)
    │ reads ~/.claude/usage-data/session-meta/*.json
    │ checks running processes (pgrep)
    │
    ▼
SessionManager.updateSessions()
    │ diffs previous state vs new state
    │ detects transitions
    │
    ├──▶ MenuBarView (UI update)
    │
    └──▶ NotificationManager (if state changed to needsInput)
```

### Session Model

```swift
struct AgentSession: Identifiable {
    let id: String              // session UUID
    let agentType: String       // "claude-code", "aider", etc.
    let projectPath: String     // e.g. "/Users/.../my-project"
    let projectName: String     // e.g. "my-project"
    let gitBranch: String?      // e.g. "feature/auth"
    let summary: String         // one-line description
    let status: SessionStatus   // .working, .needsInput, .done
    let startTime: Date
    let lastActivity: Date
}

enum SessionStatus {
    case working
    case needsInput
    case done
}
```

## Project Structure

```
Sideline/
├── README.md
├── LICENSE                          (MIT)
├── Sideline.xcodeproj/
├── Sideline/
│   ├── SidelineApp.swift            (app entry point, menu bar setup)
│   ├── Models/
│   │   ├── AgentSession.swift
│   │   └── SessionStatus.swift
│   ├── Plugins/
│   │   ├── AgentPlugin.swift        (protocol)
│   │   └── ClaudeCodePlugin.swift   (reads ~/.claude/)
│   ├── Services/
│   │   ├── SessionManager.swift     (aggregator, state machine)
│   │   ├── NotificationManager.swift
│   │   ├── ProcessMonitor.swift     (pgrep wrapper)
│   │   └── TerminalFocuser.swift    (AppleScript to focus terminal tab)
│   ├── Views/
│   │   ├── MenuBarView.swift
│   │   └── SessionRowView.swift
│   └── Assets.xcassets/
├── SidelineTests/                   (unit tests)
│   ├── ClaudeCodePluginTests.swift
│   ├── SessionManagerTests.swift
│   └── ProcessMonitorTests.swift
└── SidelineE2ETests/                (end-to-end tests)
    └── SessionLifecycleTests.swift
```

## MVP Scope (v0.1)

1. Menu bar icon with status indicator (green/orange)
2. Dropdown showing active Claude Code sessions
3. Per-session: project name, git branch, status, summary
4. macOS notification when a session transitions to `needsInput`
5. Auto-discover sessions via FSEvents on `~/.claude/projects/`
6. No settings UI — sensible defaults only

## Future (v0.2+)

- Aider plugin (reads `~/.aider/`)
- Codex/Gemini CLI plugins
- Settings: notification preferences, polling interval
- Keyboard shortcut to open/dismiss
- Homebrew cask distribution

## Testing Strategy

### Unit Tests
- `ClaudeCodePlugin`: mock JSONL files, verify session discovery and state detection
- `SessionManager`: test state transitions (working -> needsInput -> done), deduplication
- `NotificationManager`: verify notifications fire only on correct transitions
- `ProcessMonitor`: mock process list, verify PID-to-session mapping
- `TerminalFocuser`: test AppleScript command generation

### E2E Tests
- Launch app, create fake `~/.claude/projects/` JSONL files, verify sessions appear in menu
- Simulate state transitions by appending to JSONL files, verify notification delivery
- Simulate process exit, verify session transitions to `done`
- Test notification click focuses correct terminal (requires Accessibility permission in CI)
- Test dismissing done sessions removes them from the list

## Verification

1. Build & run the Xcode project
2. Start 2-3 Claude Code sessions in different terminal tabs
3. Verify the menu bar icon appears and shows sessions
4. Send a message in one session, verify status changes to `working`
5. Wait for Claude to respond and ask for input — verify notification fires
6. Exit a session — verify it shows as `done` then disappears
7. Run `swift test` — all unit tests pass
8. Run E2E test suite — all integration tests pass
