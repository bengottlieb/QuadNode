import SwiftUI
import QuadLink
import QuadModels

/// Where "Take Over" stands for a session another app has open on its Mac (docs/protocol.md §7): from the live
/// state's `takeOver` and the prompt-less `takeOver` command this Mac sent, if any.
enum RemoteTakeOverPhase: Hashable {
	case available
	/// Its Mac's reason it can't be taken over now.
	case blocked(String)
	/// Sent and not refused; it stays so until the live state says the session is hosted there.
	case inProgress

	/// Nil when no takeover applies: the session is hosted there, can't be controlled at all, or its Mac doesn't say.
	init?(_ state: SessionLiveState, sent status: SentCommand.Status?, nodeName mac: String) {
		guard state.reason == .notHosted, let takeOver = state.takeOver else { return nil }
		switch (status, takeOver) {
		case (.sending?, _), (.done?, _): self = .inProgress
		case (_, .available): self = .available
		case (_, .blocked(let reason)): self = .blocked(reason.isEmpty ? RemoteControlText.takeOverBlocked(mac) : reason)
		}
	}
}
