import SwiftUI
import QuadSessions

/// Wording for a conversation open in more than one app: there's no lock, the next message wins and the others must
/// reload (docs/protocol.md §4).
enum OpenElsewhereText {
	static func names(_ apps: [SessionProcessStatus.App]) -> String {
		apps.map(\.displayName).formatted(.list(type: .and))
	}

	/// "Open in 2 apps".
	static func badge(_ apps: [SessionProcessStatus.App]) -> String {
		"Open in \(apps.count) apps"
	}

	static func explanation(_ apps: [SessionProcessStatus.App]) -> String {
		"Open in \(names(apps)). Whoever sends the next message continues the conversation; the others' next message is refused until they reload."
	}

	/// The note above a QuadNode chat's composer: "Also open in Terminal · your next message continues it here".
	static func chatNote(others: [SessionProcessStatus.App]) -> String {
		"Also open in \(names(others)) · your next message continues it here"
	}

	/// The refused-prompt row's headline: "Terminal continued this conversation — Reload to catch up".
	static func continuedElsewhere(by app: SessionProcessStatus.App?) -> String {
		"\(app.map(\.displayName) ?? "Another app") continued this conversation — Reload to catch up"
	}
}

/// A compact "Open in N apps" (symbol and count) for sidebar rows, with the next-message-wins explanation as its tooltip; nothing for one app.
struct OpenAppsBadge: View {
	let apps: [SessionProcessStatus.App]

	var body: some View {
		if apps.count > 1 {
			Label(apps.count.formatted(), systemImage: "rectangle.on.rectangle")
				.monospacedDigit()
				.lineLimit(1)
				.fixedSize()
				.accessibilityLabel(OpenElsewhereText.badge(apps))
				.help(OpenElsewhereText.explanation(apps))
		}
	}
}

/// Above a QuadNode chat's composer while another app has the same conversation open.
struct AlsoOpenNote: View {
	let others: [SessionProcessStatus.App]

	var body: some View {
		Label(OpenElsewhereText.chatNote(others: others), systemImage: "rectangle.on.rectangle")
			.font(.callout)
			.foregroundStyle(.secondary)
			.help(OpenElsewhereText.explanation([.quadNode] + others))
			.frame(maxWidth: .infinity, alignment: .leading)
			.padding(.horizontal)
	}
}
