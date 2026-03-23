import Testing
import Foundation
@testable import SidelineCore

@Suite("ClaudeTranscriptParser Tests")
struct ClaudeTranscriptParserTests {
    let parser = ClaudeTranscriptParser()

    @Test("Determine status: end_turn with alive PID is needsInput")
    func endTurnNeedsInput() {
        let entries = [
            TranscriptEntry(type: "user", role: "user", stopReason: nil, textContent: "Hello", gitBranch: nil, timestamp: nil),
            TranscriptEntry(type: "assistant", role: "assistant", stopReason: "end_turn", textContent: "Done!", gitBranch: nil, timestamp: nil),
        ]
        let status = parser.determineStatus(entries: entries, pidAlive: true)
        #expect(status == .needsInput)
    }

    @Test("Determine status: tool_use with alive PID is working")
    func toolUseWorking() {
        let entries = [
            TranscriptEntry(type: "assistant", role: "assistant", stopReason: "tool_use", textContent: nil, gitBranch: nil, timestamp: nil),
        ]
        let status = parser.determineStatus(entries: entries, pidAlive: true)
        #expect(status == .working)
    }

    @Test("Determine status: progress entry is working")
    func progressWorking() {
        let entries = [
            TranscriptEntry(type: "progress", role: nil, stopReason: nil, textContent: "Running tests...", gitBranch: nil, timestamp: nil),
        ]
        let status = parser.determineStatus(entries: entries, pidAlive: true)
        #expect(status == .working)
    }

    @Test("Determine status: dead PID is always done")
    func deadPidDone() {
        let entries = [
            TranscriptEntry(type: "assistant", role: "assistant", stopReason: "end_turn", textContent: "Ready", gitBranch: nil, timestamp: nil),
        ]
        let status = parser.determineStatus(entries: entries, pidAlive: false)
        #expect(status == .done)
    }

    @Test("Determine status: no entries with alive PID is working")
    func noEntriesWorking() {
        let status = parser.determineStatus(entries: [], pidAlive: true)
        #expect(status == .working)
    }

    @Test("Extract summary from last assistant message")
    func extractSummaryAssistant() {
        let entries = [
            TranscriptEntry(type: "user", role: "user", stopReason: nil, textContent: "Fix the bug", gitBranch: nil, timestamp: nil),
            TranscriptEntry(type: "assistant", role: "assistant", stopReason: "end_turn", textContent: "I've fixed the authentication bug in login.swift", gitBranch: nil, timestamp: nil),
        ]
        let summary = parser.extractSummary(entries: entries)
        #expect(summary == "I've fixed the authentication bug in login.swift")
    }

    @Test("Extract summary falls back to first user message")
    func extractSummaryFallback() {
        let entries = [
            TranscriptEntry(type: "user", role: "user", stopReason: nil, textContent: "Fix the authentication bug", gitBranch: nil, timestamp: nil),
        ]
        let summary = parser.extractSummary(entries: entries)
        #expect(summary == "Fix the authentication bug")
    }

    @Test("Extract summary truncates long text")
    func extractSummaryTruncation() {
        let longText = String(repeating: "a", count: 200)
        let entries = [
            TranscriptEntry(type: "assistant", role: "assistant", stopReason: "end_turn", textContent: longText, gitBranch: nil, timestamp: nil),
        ]
        let summary = parser.extractSummary(entries: entries)
        #expect(summary != nil)
        #expect(summary!.count <= 80)
        #expect(summary!.hasSuffix("…"))
    }

    @Test("Extract git branch from entries")
    func extractGitBranch() {
        let entries = [
            TranscriptEntry(type: "user", role: "user", stopReason: nil, textContent: "Hello", gitBranch: "main", timestamp: nil),
            TranscriptEntry(type: "assistant", role: "assistant", stopReason: "end_turn", textContent: "Hi", gitBranch: "feature/auth", timestamp: nil),
        ]
        let branch = parser.extractGitBranch(entries: entries)
        #expect(branch == "feature/auth")
    }

    @Test("Extract git branch returns nil when none present")
    func extractGitBranchNil() {
        let entries = [
            TranscriptEntry(type: "user", role: "user", stopReason: nil, textContent: "Hello", gitBranch: nil, timestamp: nil),
        ]
        let branch = parser.extractGitBranch(entries: entries)
        #expect(branch == nil)
    }
}
