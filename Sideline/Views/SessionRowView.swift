import SwiftUI
import SidelineCore

struct SessionRowView: View {
    let session: AgentSession
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(session.projectName)
                        .font(.system(.body, weight: .medium))
                        .lineLimit(1)

                    if let branch = session.gitBranch {
                        Text(branch)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }

                    Spacer()

                    Text(session.agentType.rawValue)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(
                            RoundedRectangle(cornerRadius: 3)
                                .fill(Color.secondary.opacity(0.15))
                        )
                }

                Text(session.summary)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Text(statusLabel)
                        .font(.caption2)
                        .foregroundColor(statusColor)

                    if let startTime = session.startTime {
                        Text("·")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        Text(relativeTime(from: startTime))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
            }

            if session.status == .done {
                Button(action: onDismiss) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary.opacity(0.5))
                        .font(.system(size: 14))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }

    private var statusColor: Color {
        switch session.status {
        case .working: .green
        case .needsInput: .orange
        case .done: .gray
        }
    }

    private var statusLabel: String {
        switch session.status {
        case .working: "Working"
        case .needsInput: "Needs input"
        case .done: "Done"
        }
    }

    private func relativeTime(from date: Date) -> String {
        let interval = Date().timeIntervalSince(date)
        if interval < 60 { return "just now" }
        if interval < 3600 { return "\(Int(interval / 60))m ago" }
        return "\(Int(interval / 3600))h ago"
    }
}
