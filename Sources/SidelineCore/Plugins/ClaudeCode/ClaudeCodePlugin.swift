import Foundation

public final class ClaudeCodePlugin: AgentPlugin, @unchecked Sendable {
    public let agentType: AgentType = .claudeCode
    public let processPatterns = ["claude"]

    private let claudeDir: URL
    private let sessionReader: ClaudeSessionFileReader
    private let transcriptParser: ClaudeTranscriptParser

    public init(claudeDir: URL? = nil) {
        let dir = claudeDir ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude")
        self.claudeDir = dir
        self.sessionReader = ClaudeSessionFileReader(claudeDir: dir)
        self.transcriptParser = ClaudeTranscriptParser()
    }

    public func discoverFileSessions() async -> [AgentSession] {
        let metas = sessionReader.readAllSessions()
        return metas.compactMap { meta in
            buildSessionFromMeta(meta)
        }
    }

    public func buildSession(from process: DetectedProcess) async -> AgentSession {
        // Try to read rich session metadata from ~/.claude/sessions/{pid}.json
        if let meta = sessionReader.readSession(pid: process.pid) {
            if let session = buildSessionFromMeta(meta) {
                return session
            }
        }

        // Fallback to basic process info
        let projectPath = process.cwd ?? "/"
        let projectName = URL(fileURLWithPath: projectPath).lastPathComponent

        return AgentSession(
            id: "\(agentType.rawValue):\(process.pid)",
            agentType: agentType,
            pid: process.pid,
            tty: process.tty,
            projectPath: projectPath,
            projectName: projectName,
            summary: "Claude Code session",
            status: .working,
            startTime: nil,
            lastActivity: Date()
        )
    }

    public func refreshStatus(for session: AgentSession) async -> SessionStatus {
        guard let pid = session.pid else { return .done }
        guard isProcessAlive(pid) else { return .done }

        // Try to read transcript for accurate status
        if let sessionId = session.sessionId {
            let entries = readTranscript(projectPath: session.projectPath, sessionId: sessionId)
            if !entries.isEmpty {
                return transcriptParser.determineStatus(entries: entries, pidAlive: true)
            }
        }

        return .working
    }

    // MARK: - Private

    private func buildSessionFromMeta(_ meta: ClaudeSessionMeta) -> AgentSession? {
        let pid = Int32(meta.pid)
        let alive = isProcessAlive(pid)

        let projectPath = meta.cwd
        let projectName = URL(fileURLWithPath: projectPath).lastPathComponent
        let startTime = Date(timeIntervalSince1970: Double(meta.startedAt) / 1000.0)

        // Read transcript for status, summary, and git branch
        let entries = readTranscript(projectPath: projectPath, sessionId: meta.sessionId)
        let status = transcriptParser.determineStatus(entries: entries, pidAlive: alive)
        let summary = transcriptParser.extractSummary(entries: entries) ?? "Claude Code session"
        let gitBranch = transcriptParser.extractGitBranch(entries: entries)

        return AgentSession(
            id: "\(agentType.rawValue):\(meta.sessionId)",
            agentType: agentType,
            pid: pid,
            sessionId: meta.sessionId,
            projectPath: projectPath,
            projectName: projectName,
            gitBranch: gitBranch,
            summary: summary,
            status: status,
            startTime: startTime,
            lastActivity: Date()
        )
    }

    private func readTranscript(projectPath: String, sessionId: String) -> [TranscriptEntry] {
        // Claude Code stores transcripts at ~/.claude/projects/{encoded-path}/{sessionId}.jsonl
        // The encoded path replaces "/" with "-"
        let encodedPath = projectPath.replacingOccurrences(of: "/", with: "-")
        let projectDir = claudeDir.appendingPathComponent("projects").appendingPathComponent(encodedPath)
        let transcriptURL = projectDir.appendingPathComponent("\(sessionId).jsonl")
        return transcriptParser.readTail(of: transcriptURL)
    }
}
