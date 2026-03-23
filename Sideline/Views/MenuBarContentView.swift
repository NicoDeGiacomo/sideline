import SwiftUI
import SidelineCore

struct MenuBarContentView: View {
    @Bindable var sessionManager: SessionManager

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if sessionManager.sessions.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "eyes")
                        .font(.system(size: 24))
                        .foregroundColor(.secondary)
                    Text("No active agent sessions")
                        .foregroundColor(.secondary)
                        .font(.callout)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(sessionManager.sessions) { session in
                            SessionRowView(session: session) {
                                sessionManager.dismiss(sessionId: session.id)
                            }
                            Divider()
                        }
                    }
                }
                .frame(maxHeight: 400)
            }

            Divider()

            HStack {
                Text("Sideline")
                    .font(.caption)
                    .foregroundColor(.secondary)

                if !sessionManager.sessions.isEmpty {
                    Text("·")
                        .foregroundColor(.secondary)
                    Text("\(sessionManager.sessions.count) session\(sessionManager.sessions.count == 1 ? "" : "s")")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                if sessionManager.sessions.contains(where: { $0.status == .done }) {
                    Button("Clear Done") {
                        let doneSessions = sessionManager.sessions.filter { $0.status == .done }
                        for session in doneSessions {
                            sessionManager.dismiss(sessionId: session.id)
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundColor(.blue)
                }

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundColor(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .frame(width: 340)
    }
}
