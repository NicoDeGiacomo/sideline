import Foundation

public enum SessionStatus: String, Sendable, Equatable, CaseIterable {
    case working
    case needsInput
    case done
}

public enum AgentType: String, Sendable, Equatable, CaseIterable {
    case claudeCode = "Claude Code"
    case aider = "Aider"
    case codexCLI = "Codex CLI"
    case copilot = "Copilot"
    case kiwi = "Kiwi"
    case geminiCLI = "Gemini CLI"
    case unknown = "Unknown"
}

public struct AgentSession: Identifiable, Sendable, Equatable {
    public let id: String
    public let agentType: AgentType
    public let pid: Int32?
    public let tty: String?
    public let sessionId: String?
    public let projectPath: String
    public let projectName: String
    public let gitBranch: String?
    public let summary: String
    public let status: SessionStatus
    public let startTime: Date?
    public let lastActivity: Date

    public init(
        id: String,
        agentType: AgentType,
        pid: Int32?,
        tty: String? = nil,
        sessionId: String? = nil,
        projectPath: String,
        projectName: String,
        gitBranch: String? = nil,
        summary: String,
        status: SessionStatus,
        startTime: Date? = nil,
        lastActivity: Date = Date()
    ) {
        self.id = id
        self.agentType = agentType
        self.pid = pid
        self.tty = tty
        self.sessionId = sessionId
        self.projectPath = projectPath
        self.projectName = projectName
        self.gitBranch = gitBranch
        self.summary = summary
        self.status = status
        self.startTime = startTime
        self.lastActivity = lastActivity
    }
}
