import Foundation

// MARK: - JSONL transcript models

public struct TranscriptEntry: Sendable {
    public let type: String
    public let role: String?
    public let stopReason: String?
    public let textContent: String?
    public let gitBranch: String?
    public let timestamp: String?
}

/// Parses Claude Code JSONL transcript files by reading only the tail.
public struct ClaudeTranscriptParser: Sendable {
    public init() {}

    /// Read the last N lines from a JSONL file without loading the entire file.
    public func readTail(of url: URL, lineCount: Int = 20) -> [TranscriptEntry] {
        guard let fileHandle = try? FileHandle(forReadingFrom: url) else { return [] }
        defer { try? fileHandle.close() }

        let fileSize = fileHandle.seekToEndOfFile()
        guard fileSize > 0 else { return [] }

        // Read up to 64KB from the end — should contain enough lines
        let readSize = min(fileSize, 65536)
        let offset = fileSize - readSize
        fileHandle.seek(toFileOffset: offset)

        guard let data = try? fileHandle.readToEnd(),
              let text = String(data: data, encoding: .utf8) else { return [] }

        let lines = text.split(separator: "\n", omittingEmptySubsequences: true).suffix(lineCount)
        return lines.compactMap { parseEntry(String($0)) }
    }

    /// Parse a single JSONL line into a TranscriptEntry
    private func parseEntry(_ line: String) -> TranscriptEntry? {
        guard let data = line.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        let type = json["type"] as? String ?? "unknown"

        // Skip non-conversation types
        guard type == "user" || type == "assistant" || type == "progress" || type == "system" else {
            return nil
        }

        var role: String?
        var stopReason: String?
        var textContent: String?

        if let message = json["message"] as? [String: Any] {
            role = message["role"] as? String
            stopReason = message["stop_reason"] as? String

            // Extract text from content (can be string or array of blocks)
            if let content = message["content"] as? String {
                textContent = content
            } else if let blocks = message["content"] as? [[String: Any]] {
                textContent = blocks.compactMap { block -> String? in
                    guard block["type"] as? String == "text" else { return nil }
                    return block["text"] as? String
                }.joined(separator: " ")
            }
        }

        // Progress messages have data.message
        if type == "progress", let progressData = json["data"] as? [String: Any] {
            textContent = progressData["message"] as? String
        }

        let gitBranch = json["gitBranch"] as? String

        return TranscriptEntry(
            type: type,
            role: role,
            stopReason: stopReason,
            textContent: textContent,
            gitBranch: gitBranch,
            timestamp: json["timestamp"] as? String
        )
    }

    /// Determine session status from transcript entries
    public func determineStatus(entries: [TranscriptEntry], pidAlive: Bool) -> SessionStatus {
        guard pidAlive else { return .done }

        // Find the last meaningful entry (assistant or progress)
        let meaningful = entries.filter { $0.type == "assistant" || $0.type == "progress" }
        guard let last = meaningful.last else { return .working }

        if last.type == "assistant" && last.stopReason == "end_turn" {
            return .needsInput
        }

        return .working
    }

    /// Extract a summary from the transcript entries
    public func extractSummary(entries: [TranscriptEntry]) -> String? {
        // Try the last assistant message with actual text
        if let lastAssistant = entries.last(where: { $0.type == "assistant" && $0.textContent != nil }) {
            let text = lastAssistant.textContent ?? ""
            return truncateSummary(text)
        }

        // Fall back to first user message
        if let firstUser = entries.first(where: { $0.type == "user" && $0.textContent != nil }) {
            let text = firstUser.textContent ?? ""
            return truncateSummary(text)
        }

        return nil
    }

    /// Extract git branch from the most recent entry that has one
    public func extractGitBranch(entries: [TranscriptEntry]) -> String? {
        entries.last(where: { $0.gitBranch != nil })?.gitBranch
    }

    private func truncateSummary(_ text: String, maxLength: Int = 80) -> String {
        let cleaned = text.replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.count <= maxLength { return cleaned }
        return String(cleaned.prefix(maxLength - 1)) + "…"
    }
}
