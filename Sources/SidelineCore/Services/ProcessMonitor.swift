import Foundation

public struct DetectedProcess: Sendable, Equatable {
    public let pid: Int32
    public let command: String
    public let tty: String?
    public let cwd: String?
    public let agentType: AgentType

    public init(pid: Int32, command: String, tty: String? = nil, cwd: String? = nil, agentType: AgentType) {
        self.pid = pid
        self.command = command
        self.tty = tty
        self.cwd = cwd
        self.agentType = agentType
    }
}

public protocol ProcessMonitoring: Sendable {
    func detectAgentProcesses() async -> [DetectedProcess]
}

public final class ProcessMonitor: ProcessMonitoring, Sendable {
    private let patterns: [(pattern: String, agentType: AgentType)]

    public init(patterns: [(pattern: String, agentType: AgentType)]? = nil) {
        self.patterns = patterns ?? Self.defaultPatterns
    }

    public static let defaultPatterns: [(pattern: String, agentType: AgentType)] = [
        ("claude", .claudeCode),
        ("aider", .aider),
        ("codex", .codexCLI),
        ("copilot", .copilot),
        ("kiwi", .kiwi),
        ("gemini", .geminiCLI),
    ]

    public func detectAgentProcesses() async -> [DetectedProcess] {
        var results: [DetectedProcess] = []

        for (pattern, agentType) in patterns {
            let pids = await findProcesses(matching: pattern)
            for (pid, command) in pids {
                let tty = await getTTY(for: pid)
                let cwd = await getCwd(for: pid)
                results.append(DetectedProcess(
                    pid: pid,
                    command: command,
                    tty: tty,
                    cwd: cwd,
                    agentType: agentType
                ))
            }
        }

        return results
    }

    private func findProcesses(matching pattern: String) async -> [(pid: Int32, command: String)] {
        guard let output = await runCommand("/usr/bin/pgrep", arguments: ["-la", pattern]) else {
            return []
        }

        var results: [(Int32, String)] = []
        for line in output.split(separator: "\n") {
            let parts = line.split(separator: " ", maxSplits: 1)
            guard parts.count >= 1, let pid = Int32(parts[0]) else { continue }

            // Skip our own process
            if pid == ProcessInfo.processInfo.processIdentifier { continue }

            let command = parts.count > 1 ? String(parts[1]) : pattern
            results.append((pid, command))
        }
        return results
    }

    private func getTTY(for pid: Int32) async -> String? {
        guard let output = await runCommand("/bin/ps", arguments: ["-p", "\(pid)", "-o", "tty="]) else {
            return nil
        }
        let tty = output.trimmingCharacters(in: .whitespacesAndNewlines)
        return tty.isEmpty || tty == "??" ? nil : tty
    }

    private func getCwd(for pid: Int32) async -> String? {
        guard let output = await runCommand("/usr/sbin/lsof", arguments: ["-p", "\(pid)", "-Fn", "-a", "-d", "cwd"]) else {
            return nil
        }

        // lsof output format: lines starting with 'n' after 'fcwd' contain the path
        let lines = output.split(separator: "\n")
        for (index, line) in lines.enumerated() {
            if line == "fcwd" || line.hasPrefix("f") && line.contains("cwd") {
                if index + 1 < lines.count {
                    let pathLine = String(lines[index + 1])
                    if pathLine.hasPrefix("n") {
                        return String(pathLine.dropFirst())
                    }
                }
            }
        }

        // Fallback: find any line starting with 'n/' after a 'cwd' marker
        var foundCwd = false
        for line in lines {
            let s = String(line)
            if s.contains("cwd") { foundCwd = true; continue }
            if foundCwd && s.hasPrefix("n/") {
                return String(s.dropFirst())
            }
        }

        return nil
    }

    private func runCommand(_ path: String, arguments: [String]) async -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()

            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            return String(data: data, encoding: .utf8)
        } catch {
            return nil
        }
    }
}

/// Check if a process with the given PID is still running
public func isProcessAlive(_ pid: Int32) -> Bool {
    kill(pid, 0) == 0
}
