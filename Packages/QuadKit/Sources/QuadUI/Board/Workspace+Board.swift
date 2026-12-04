import Foundation
import QuadSessions

extension Workspace {
	/// Selects the hosted session continuing the session, else the stored session.
	public func select(_ session: SessionSummary) {
		selection = hostedSession(for: session).map { .hosted($0.id) } ?? .session(session.id)
	}

	/// Why the session's hosted session waits on the user, else the agent's unanswered ask (on one line); for another
	/// Mac's session, the ask that Mac published.
	public func attentionReason(for session: SessionSummary) -> String? {
		hostedSession(for: session)?.fold.attentionReason ?? (session.pendingAsk ?? session.remote?.session.pendingAsk).map { $0.split(whereSeparator: \.isNewline).joined(separator: " ") }
	}
}
