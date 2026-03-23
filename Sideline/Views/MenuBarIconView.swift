import SwiftUI
import SidelineCore

struct MenuBarIconView: View {
    let sessionManager: SessionManager

    private var needsInputCount: Int {
        sessionManager.sessions.filter { $0.status == .needsInput }.count
    }

    private var hasNeedsInput: Bool {
        needsInputCount > 0
    }

    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: hasNeedsInput ? "circle.fill" : "circle")
                .foregroundColor(hasNeedsInput ? .orange : .primary)
                .font(.system(size: 10))

            if needsInputCount > 0 {
                Text("\(needsInputCount)")
                    .font(.system(size: 9, weight: .bold))
            }
        }
        .onAppear {
            sessionManager.start()
        }
    }
}
