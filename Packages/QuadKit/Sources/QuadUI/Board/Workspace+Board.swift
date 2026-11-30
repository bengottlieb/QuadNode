import Foundation
import QuadSessions

extension Workspace {
	/// Selects the QuadNode chat continuing the session, else the stored session.
	public func select(_ session: SessionSummary) {
		selection = chat(for: session).map { .chat($0.id) } ?? .session(session.id)
	}

	/// Why the session's QuadNode chat waits on the user, if it does.
	public func attentionReason(for session: SessionSummary) -> String? {
		chat(for: session)?.fold.attentionReason
	}
}
