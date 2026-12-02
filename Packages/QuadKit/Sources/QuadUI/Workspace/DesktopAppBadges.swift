import SwiftUI
import QuadSessions

extension Workspace {
	/// The desktop app profiles a session was opened in, named only when the machine has more than one.
	func desktopAppLabels(cliSessionId: String?) -> [String] {
		guard desktopProfileCount > 1, let cliSessionId else { return [] }
		return DesktopAppLink.labels(cliSessionId: cliSessionId, index: desktopSessions)
	}

	func desktopAppLabels(for session: SessionSummary) -> [String] {
		session.provider == .claude ? desktopAppLabels(cliSessionId: session.rawID) : []
	}
}

/// One capsule per desktop app profile the session belongs to.
struct DesktopAppBadges: View {
	let labels: [String]

	var body: some View {
		ForEach(labels, id: \.self) { label in
			SessionBadge(title: label, color: .secondary)
				.help(label == "Main" ? "Opened in the main desktop app" : "Opened in the \(label) desktop app")
		}
	}
}
