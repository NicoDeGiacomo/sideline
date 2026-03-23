import Foundation
import AppKit

public struct TerminalFocuser: Sendable {
    public init() {}

    /// Attempt to bring the terminal application to the foreground.
    /// This is best-effort — it activates the terminal app but may not select the specific tab.
    public func focusTerminal(tty: String? = nil) {
        // Try to find a running terminal app and activate it
        let terminalApps = [
            "com.apple.Terminal",
            "com.googlecode.iterm2",
            "dev.warp.Warp-Stable",
            "com.mitchellh.ghostty",
        ]

        for bundleId in terminalApps {
            if let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleId).first {
                app.activate()
                return
            }
        }
    }
}
