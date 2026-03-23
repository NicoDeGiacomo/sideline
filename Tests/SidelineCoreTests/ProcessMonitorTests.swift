import Testing
@testable import SidelineCore

struct MockProcessMonitor: ProcessMonitoring {
    let processes: [DetectedProcess]

    func detectAgentProcesses() async -> [DetectedProcess] {
        processes
    }
}

@Suite("ProcessMonitor Tests")
struct ProcessMonitorTests {
    @Test("Empty process list returns no sessions")
    func emptyProcessList() async {
        let monitor = MockProcessMonitor(processes: [])
        let result = await monitor.detectAgentProcesses()
        #expect(result.isEmpty)
    }

    @Test("Mock processes are returned correctly")
    func mockProcessesReturned() async {
        let processes = [
            DetectedProcess(pid: 100, command: "claude", tty: "ttys001", cwd: "/Users/test/project", agentType: .claudeCode),
            DetectedProcess(pid: 200, command: "aider", tty: "ttys002", cwd: "/Users/test/other", agentType: .aider),
        ]
        let monitor = MockProcessMonitor(processes: processes)
        let result = await monitor.detectAgentProcesses()
        #expect(result.count == 2)
        #expect(result[0].agentType == .claudeCode)
        #expect(result[1].agentType == .aider)
    }

    @Test("isProcessAlive returns false for non-existent PID")
    func processAliveCheck() {
        // PID 99999999 should not exist
        #expect(!isProcessAlive(99999999))
    }
}
