import Foundation

public struct GenericProcessPlugin: AgentPlugin {
    public let agentType: AgentType
    public let processPatterns: [String]

    public init(agentType: AgentType, processPatterns: [String]) {
        self.agentType = agentType
        self.processPatterns = processPatterns
    }
}
