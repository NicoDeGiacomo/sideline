import SwiftUI
import SidelineCore

@main
struct SidelineApp: App {
    @State private var sessionManager: SessionManager
    private let notificationManager = NotificationManager()
    private let terminalFocuser = TerminalFocuser()

    init() {
        let processMonitor = ProcessMonitor()
        let plugins: [AgentPlugin] = [
            ClaudeCodePlugin(),
            GenericProcessPlugin(agentType: .aider, processPatterns: ["aider"]),
            GenericProcessPlugin(agentType: .codexCLI, processPatterns: ["codex"]),
            GenericProcessPlugin(agentType: .copilot, processPatterns: ["copilot"]),
            GenericProcessPlugin(agentType: .kiwi, processPatterns: ["kiwi"]),
            GenericProcessPlugin(agentType: .geminiCLI, processPatterns: ["gemini"]),
        ]
        let manager = SessionManager(
            plugins: plugins,
            processMonitor: processMonitor
        )
        _sessionManager = State(initialValue: manager)
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarContentView(sessionManager: sessionManager)
                .onAppear {
                    setupNotifications()
                }
        } label: {
            MenuBarIconView(sessionManager: sessionManager)
        }
        .menuBarExtraStyle(.window)
    }

    private func setupNotifications() {
        Task {
            await notificationManager.requestPermission()
        }

        sessionManager.onTransitions = { [notificationManager] transitions in
            notificationManager.handleTransitions(transitions)
        }

        // Listen for focus terminal requests from notification clicks
        NotificationCenter.default.addObserver(
            forName: .sidelineFocusTerminal,
            object: nil,
            queue: .main
        ) { notification in
            terminalFocuser.focusTerminal()
        }
    }
}
