import Foundation

public struct SessionTransition: Sendable {
    public let session: AgentSession
    public let previousStatus: SessionStatus?
    public let newStatus: SessionStatus

    public init(session: AgentSession, previousStatus: SessionStatus?, newStatus: SessionStatus) {
        self.session = session
        self.previousStatus = previousStatus
        self.newStatus = newStatus
    }
}
