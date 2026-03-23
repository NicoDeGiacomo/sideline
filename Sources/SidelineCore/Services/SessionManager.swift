import Foundation

@Observable
public final class SessionManager: @unchecked Sendable {
    public private(set) var sessions: [AgentSession] = []
    public private(set) var transitions: [SessionTransition] = []

    private let plugins: [AgentPlugin]
    private let processMonitor: ProcessMonitoring
    private let refreshInterval: TimeInterval
    private var refreshTask: Task<Void, Never>?

    /// Callback fired when transitions occur (used by NotificationManager)
    public var onTransitions: (([SessionTransition]) -> Void)?

    private var previousSessionMap: [String: AgentSession] = [:]
    private var dismissedSessionIds: Set<String> = []

    public init(
        plugins: [AgentPlugin],
        processMonitor: ProcessMonitoring,
        refreshInterval: TimeInterval = 2.0
    ) {
        self.plugins = plugins
        self.processMonitor = processMonitor
        self.refreshInterval = refreshInterval
    }

    public func start() {
        refreshTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                await self.refresh()
                try? await Task.sleep(for: .seconds(self.refreshInterval))
            }
        }
    }

    public func stop() {
        refreshTask?.cancel()
        refreshTask = nil
    }

    public func refresh() async {
        // 1. Detect running processes
        let detectedProcesses = await processMonitor.detectAgentProcesses()

        // 2. Build sessions from detected processes via matching plugins
        var newSessions: [AgentSession] = []
        var seenIds: Set<String> = []

        for process in detectedProcesses {
            let plugin = pluginFor(process.agentType)
            let session = await plugin.buildSession(from: process)
            if !seenIds.contains(session.id) && !dismissedSessionIds.contains(session.id) {
                newSessions.append(session)
                seenIds.insert(session.id)
            }
        }

        // 3. Discover file-based sessions from plugins
        for plugin in plugins {
            let fileSessions = await plugin.discoverFileSessions()
            for session in fileSessions {
                if !seenIds.contains(session.id) && !dismissedSessionIds.contains(session.id) {
                    newSessions.append(session)
                    seenIds.insert(session.id)
                }
            }
        }

        // 4. Refresh status for previously-known sessions that are now gone from process list
        for previous in previousSessionMap.values {
            if !seenIds.contains(previous.id) && !dismissedSessionIds.contains(previous.id) {
                // Process disappeared — mark as done
                if previous.status != .done {
                    let doneSession = AgentSession(
                        id: previous.id,
                        agentType: previous.agentType,
                        pid: previous.pid,
                        tty: previous.tty,
                        sessionId: previous.sessionId,
                        projectPath: previous.projectPath,
                        projectName: previous.projectName,
                        gitBranch: previous.gitBranch,
                        summary: previous.summary,
                        status: .done,
                        startTime: previous.startTime,
                        lastActivity: Date()
                    )
                    newSessions.append(doneSession)
                    seenIds.insert(doneSession.id)
                } else {
                    // Already done — keep it in the list
                    newSessions.append(previous)
                    seenIds.insert(previous.id)
                }
            }
        }

        // 5. Compute transitions
        var newTransitions: [SessionTransition] = []
        for session in newSessions {
            let previous = previousSessionMap[session.id]
            if previous?.status != session.status {
                newTransitions.append(SessionTransition(
                    session: session,
                    previousStatus: previous?.status,
                    newStatus: session.status
                ))
            }
        }

        // 6. Update state
        let sortedSessions = newSessions.sorted { a, b in
            let statusOrder: [SessionStatus: Int] = [.needsInput: 0, .working: 1, .done: 2]
            let aOrder = statusOrder[a.status] ?? 1
            let bOrder = statusOrder[b.status] ?? 1
            if aOrder != bOrder { return aOrder < bOrder }
            return a.lastActivity > b.lastActivity
        }

        sessions = sortedSessions
        transitions = newTransitions
        previousSessionMap = Dictionary(uniqueKeysWithValues: newSessions.map { ($0.id, $0) })

        if !newTransitions.isEmpty {
            onTransitions?(newTransitions)
        }
    }

    public func dismiss(sessionId: String) {
        dismissedSessionIds.insert(sessionId)
        sessions.removeAll { $0.id == sessionId }
        previousSessionMap.removeValue(forKey: sessionId)
    }

    /// Auto-dismiss done sessions older than the given interval
    public func cleanupDoneSessions(olderThan interval: TimeInterval = 300) {
        let cutoff = Date().addingTimeInterval(-interval)
        let toRemove = sessions.filter { $0.status == .done && $0.lastActivity < cutoff }
        for session in toRemove {
            dismiss(sessionId: session.id)
        }
    }

    private func pluginFor(_ agentType: AgentType) -> AgentPlugin {
        plugins.first { $0.agentType == agentType }
            ?? GenericProcessPlugin(agentType: agentType, processPatterns: [])
    }
}
