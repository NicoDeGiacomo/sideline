import Foundation

public protocol AgentPlugin: Sendable {
    var agentType: AgentType { get }
    var processPatterns: [String] { get }

    /// Discover sessions from file system (for agents with rich data).
    func discoverFileSessions() async -> [AgentSession]

    /// Build a session from a detected process with optional enrichment.
    func buildSession(from process: DetectedProcess) async -> AgentSession

    /// Refresh status for an existing session.
    func refreshStatus(for session: AgentSession) async -> SessionStatus
}

// MARK: - Default implementations for process-only agents

extension AgentPlugin {
    public func discoverFileSessions() async -> [AgentSession] {
        []
    }

    public func buildSession(from process: DetectedProcess) async -> AgentSession {
        let projectPath = process.cwd ?? "/"
        let projectName = URL(fileURLWithPath: projectPath).lastPathComponent

        return AgentSession(
            id: "\(agentType.rawValue):\(process.pid)",
            agentType: agentType,
            pid: process.pid,
            tty: process.tty,
            projectPath: projectPath,
            projectName: projectName,
            summary: "\(agentType.rawValue) session",
            status: .working,
            startTime: nil,
            lastActivity: Date()
        )
    }

    public func refreshStatus(for session: AgentSession) async -> SessionStatus {
        guard let pid = session.pid else { return .done }
        return isProcessAlive(pid) ? .working : .done
    }
}
