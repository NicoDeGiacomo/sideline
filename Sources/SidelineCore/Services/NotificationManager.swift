import Foundation
import UserNotifications

public final class NotificationManager: NSObject, @unchecked Sendable, UNUserNotificationCenterDelegate {
    private var isAuthorized = false

    public override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    public func requestPermission() async {
        do {
            isAuthorized = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            isAuthorized = false
        }
    }

    public func handleTransitions(_ transitions: [SessionTransition]) {
        for transition in transitions {
            // Only notify on working -> needsInput
            guard transition.previousStatus == .working,
                  transition.newStatus == .needsInput else { continue }

            sendNotification(for: transition.session)
        }
    }

    private func sendNotification(for session: AgentSession) {
        guard isAuthorized else { return }

        let content = UNMutableNotificationContent()
        content.title = "\(session.agentType.rawValue) needs input"
        content.body = "\(session.projectName): \(session.summary)"
        content.sound = .default
        content.userInfo = ["sessionId": session.id]

        // Category for actionable notifications
        content.categoryIdentifier = "SESSION_NEEDS_INPUT"

        let request = UNNotificationRequest(
            identifier: "sideline-\(session.id)-\(Date().timeIntervalSince1970)",
            content: content,
            trigger: nil // deliver immediately
        )

        UNUserNotificationCenter.current().add(request)
    }

    // MARK: - UNUserNotificationCenterDelegate

    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let userInfo = response.notification.request.content.userInfo
        guard let sessionId = userInfo["sessionId"] as? String else { return }

        // Post notification for the app to handle terminal focusing
        await MainActor.run {
            NotificationCenter.default.post(
                name: .sidelineFocusTerminal,
                object: nil,
                userInfo: ["sessionId": sessionId]
            )
        }
    }

    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

extension Notification.Name {
    public static let sidelineFocusTerminal = Notification.Name("sidelineFocusTerminal")
}
