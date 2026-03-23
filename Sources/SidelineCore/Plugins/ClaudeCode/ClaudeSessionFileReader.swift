import Foundation

// MARK: - Claude Code session file models

public struct ClaudeSessionMeta: Codable, Sendable {
    let pid: Int
    let sessionId: String
    let cwd: String
    let startedAt: Int64
}

/// Reads Claude Code session metadata from ~/.claude/sessions/{pid}.json
public struct ClaudeSessionFileReader: Sendable {
    private let sessionsDir: URL

    public init(claudeDir: URL) {
        self.sessionsDir = claudeDir.appendingPathComponent("sessions")
    }

    /// Read all active session metadata files
    public func readAllSessions() -> [ClaudeSessionMeta] {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: sessionsDir, includingPropertiesForKeys: nil) else {
            return []
        }

        return files.compactMap { url -> ClaudeSessionMeta? in
            guard url.pathExtension == "json" else { return nil }
            guard let data = try? Data(contentsOf: url) else { return nil }
            return try? JSONDecoder().decode(ClaudeSessionMeta.self, from: data)
        }
    }

    /// Read session metadata for a specific PID
    public func readSession(pid: Int32) -> ClaudeSessionMeta? {
        let url = sessionsDir.appendingPathComponent("\(pid).json")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(ClaudeSessionMeta.self, from: data)
    }
}
