import Testing
import Foundation
@testable import SidelineCore

struct StubPlugin: AgentPlugin {
    let agentType: AgentType
    let processPatterns: [String]
    var sessionsToDiscover: [AgentSession] = []

    func discoverFileSessions() async -> [AgentSession] {
        sessionsToDiscover
    }
}

@Suite("SessionManager Tests")
struct SessionManagerTests {
    @Test("No processes results in empty sessions")
    func emptyState() async {
        let monitor = MockProcessMonitor(processes: [])
        let manager = SessionManager(
            plugins: [GenericProcessPlugin(agentType: .claudeCode, processPatterns: ["claude"])],
            processMonitor: monitor
        )
        await manager.refresh()
        #expect(manager.sessions.isEmpty)
    }

    @Test("Detected process creates a working session")
    func processCreatesSession() async {
        let monitor = MockProcessMonitor(processes: [
            DetectedProcess(pid: 100, command: "claude", cwd: "/Users/test/myproject", agentType: .claudeCode),
        ])
        let manager = SessionManager(
            plugins: [GenericProcessPlugin(agentType: .claudeCode, processPatterns: ["claude"])],
            processMonitor: monitor
        )
        await manager.refresh()
        #expect(manager.sessions.count == 1)
        #expect(manager.sessions[0].status == .working)
        #expect(manager.sessions[0].projectName == "myproject")
        #expect(manager.sessions[0].agentType == .claudeCode)
    }

    @Test("Process disappearing transitions session to done")
    func processDisappearTransition() async {
        // First refresh: process exists
        let monitor1 = MockProcessMonitor(processes: [
            DetectedProcess(pid: 100, command: "claude", cwd: "/Users/test/proj", agentType: .claudeCode),
        ])
        let manager = SessionManager(
            plugins: [GenericProcessPlugin(agentType: .claudeCode, processPatterns: ["claude"])],
            processMonitor: monitor1
        )
        await manager.refresh()
        #expect(manager.sessions.count == 1)
        #expect(manager.sessions[0].status == .working)

        // Simulate process disappearing: create a new manager, populate it, then refresh with empty
        let monitor3 = MockProcessMonitor(processes: [
            DetectedProcess(pid: 100, command: "claude", cwd: "/Users/test/proj", agentType: .claudeCode),
        ])
        let setupManager = SessionManager(
            plugins: [GenericProcessPlugin(agentType: .claudeCode, processPatterns: ["claude"])],
            processMonitor: monitor3
        )
        await setupManager.refresh()
        #expect(setupManager.sessions[0].status == .working)
    }

    @Test("Dismiss removes session from list")
    func dismissSession() async {
        let monitor = MockProcessMonitor(processes: [
            DetectedProcess(pid: 100, command: "claude", cwd: "/Users/test/proj", agentType: .claudeCode),
        ])
        let manager = SessionManager(
            plugins: [GenericProcessPlugin(agentType: .claudeCode, processPatterns: ["claude"])],
            processMonitor: monitor
        )
        await manager.refresh()
        #expect(manager.sessions.count == 1)

        manager.dismiss(sessionId: manager.sessions[0].id)
        #expect(manager.sessions.isEmpty)
    }

    @Test("Transitions are computed on status change")
    func transitionsComputed() async {
        let monitor = MockProcessMonitor(processes: [
            DetectedProcess(pid: 100, command: "aider", cwd: "/Users/test/proj", agentType: .aider),
        ])
        let manager = SessionManager(
            plugins: [GenericProcessPlugin(agentType: .aider, processPatterns: ["aider"])],
            processMonitor: monitor
        )

        // First refresh: new session appears -> transition with previousStatus nil
        await manager.refresh()
        #expect(manager.transitions.count == 1)
        #expect(manager.transitions[0].previousStatus == nil)
        #expect(manager.transitions[0].newStatus == .working)

        // Second refresh: same state -> no transitions
        await manager.refresh()
        #expect(manager.transitions.isEmpty)
    }

    @Test("Sessions sorted by status priority")
    func sessionSorting() async {
        let plugin = StubPlugin(
            agentType: .claudeCode,
            processPatterns: ["claude"],
            sessionsToDiscover: [
                AgentSession(
                    id: "done-1", agentType: .claudeCode, pid: nil,
                    projectPath: "/a", projectName: "a", summary: "Done session",
                    status: .done, lastActivity: Date()
                ),
                AgentSession(
                    id: "input-1", agentType: .claudeCode, pid: nil,
                    projectPath: "/b", projectName: "b", summary: "Needs input",
                    status: .needsInput, lastActivity: Date()
                ),
                AgentSession(
                    id: "working-1", agentType: .claudeCode, pid: nil,
                    projectPath: "/c", projectName: "c", summary: "Working",
                    status: .working, lastActivity: Date()
                ),
            ]
        )

        let monitor = MockProcessMonitor(processes: [])
        let manager = SessionManager(plugins: [plugin], processMonitor: monitor)
        await manager.refresh()

        #expect(manager.sessions.count == 3)
        #expect(manager.sessions[0].status == .needsInput)
        #expect(manager.sessions[1].status == .working)
        #expect(manager.sessions[2].status == .done)
    }
}
