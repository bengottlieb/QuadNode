import Foundation
import QuadModels
import QuadSessions

/// What this Mac says when a session hosted on another Mac fell behind another app there (docs/protocol.md §7).
extension RemoteControlText {
	static let reloadTitle = "Reload"
	static let reloadingTitle = "Reloading…"

	/// The row's headline, as on the session's own Mac: "Desktop app continued this session — Reload to catch up".
	static func continuedElsewhere(_ continued: SessionLiveState.ContinuedElsewhere) -> String {
		OpenElsewhereText.continuedElsewhere(by: continued.app.flatMap(SessionProcessStatus.App.init(rawValue:)))
	}

	/// Under it: what became of the last message, and what Reload does.
	static func reloadExplanation(_ mac: String) -> String {
		"The last message wasn't sent. Reload catches QuadNode on \(mac) up with those turns; then send it again."
	}

	static func reloadHelp(_ mac: String) -> String { "Restart the agent on \(mac) on the saved transcript" }
}
