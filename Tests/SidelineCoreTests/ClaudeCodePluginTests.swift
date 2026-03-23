import Testing
import Foundation
@testable import SidelineCore

@Suite("ClaudeCodePlugin Tests")
struct ClaudeCodePluginTests {
    @Test("Session meta file is parsed correctly")
    func parseSessionMeta() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let sessionsDir = tmpDir.appendingPathComponent("sessions")
        try FileManager.default.createDirectory(at: sessionsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let meta = """
        {"pid":12345,"sessionId":"abc-123","cwd":"/Users/test/myproject","startedAt":1774075280474}
        """
        try meta.write(to: sessionsDir.appendingPathComponent("12345.json"), atomically: true, encoding: .utf8)

        let reader = ClaudeSessionFileReader(claudeDir: tmpDir)
        let sessions = reader.readAllSessions()
        #expect(sessions.count == 1)
        #expect(sessions[0].pid == 12345)
        #expect(sessions[0].sessionId == "abc-123")
        #expect(sessions[0].cwd == "/Users/test/myproject")
    }

    @Test("Session meta for specific PID")
    func readSessionByPid() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let sessionsDir = tmpDir.appendingPathComponent("sessions")
        try FileManager.default.createDirectory(at: sessionsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let meta = """
        {"pid":999,"sessionId":"def-456","cwd":"/tmp/proj","startedAt":1774075000000}
        """
        try meta.write(to: sessionsDir.appendingPathComponent("999.json"), atomically: true, encoding: .utf8)

        let reader = ClaudeSessionFileReader(claudeDir: tmpDir)
        let session = reader.readSession(pid: 999)
        #expect(session != nil)
        #expect(session?.sessionId == "def-456")
    }

    @Test("Missing session file returns nil")
    func missingSessionFile() {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let reader = ClaudeSessionFileReader(claudeDir: tmpDir)
        let session = reader.readSession(pid: 99999)
        #expect(session == nil)
    }

    @Test("Transcript tail reading parses JSONL correctly")
    func transcriptTailReading() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let jsonl = """
        {"type":"user","message":{"role":"user","content":"Fix the login bug"},"timestamp":"2026-03-21T10:00:00Z","gitBranch":"main"}
        {"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"I found the issue in auth.swift"}],"stop_reason":"end_turn"},"timestamp":"2026-03-21T10:01:00Z","gitBranch":"main"}
        """
        let url = tmpDir.appendingPathComponent("test.jsonl")
        try jsonl.write(to: url, atomically: true, encoding: .utf8)

        let parser = ClaudeTranscriptParser()
        let entries = parser.readTail(of: url)
        #expect(entries.count == 2)
        #expect(entries[0].type == "user")
        #expect(entries[0].textContent == "Fix the login bug")
        #expect(entries[1].type == "assistant")
        #expect(entries[1].stopReason == "end_turn")
        #expect(entries[1].textContent == "I found the issue in auth.swift")
        #expect(entries[1].gitBranch == "main")
    }

    @Test("Transcript with progress messages detects working status")
    func progressMessages() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let jsonl = """
        {"type":"assistant","message":{"role":"assistant","content":[{"type":"tool_use","id":"t1","name":"Bash","input":{}}],"stop_reason":"tool_use"}}
        {"type":"progress","data":{"message":"Running tests..."}}
        """
        let url = tmpDir.appendingPathComponent("test.jsonl")
        try jsonl.write(to: url, atomically: true, encoding: .utf8)

        let parser = ClaudeTranscriptParser()
        let entries = parser.readTail(of: url)
        let status = parser.determineStatus(entries: entries, pidAlive: true)
        #expect(status == .working)
    }

    @Test("Transcript with end_turn detects needsInput status")
    func endTurnStatus() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let jsonl = """
        {"type":"user","message":{"role":"user","content":"Hello"}}
        {"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"Hi! How can I help?"}],"stop_reason":"end_turn"}}
        """
        let url = tmpDir.appendingPathComponent("test.jsonl")
        try jsonl.write(to: url, atomically: true, encoding: .utf8)

        let parser = ClaudeTranscriptParser()
        let entries = parser.readTail(of: url)
        let status = parser.determineStatus(entries: entries, pidAlive: true)
        #expect(status == .needsInput)
    }

    @Test("Malformed JSONL lines are skipped gracefully")
    func malformedLines() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let jsonl = """
        not json at all
        {"type":"user","message":{"role":"user","content":"Hello"}}
        {broken json
        {"type":"assistant","message":{"role":"assistant","content":"Done","stop_reason":"end_turn"}}
        """
        let url = tmpDir.appendingPathComponent("test.jsonl")
        try jsonl.write(to: url, atomically: true, encoding: .utf8)

        let parser = ClaudeTranscriptParser()
        let entries = parser.readTail(of: url)
        #expect(entries.count == 2)
    }
}
