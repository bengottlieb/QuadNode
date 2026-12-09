import Foundation
import QuadSessions

/// Resolved and unresolved sessions (`SessionResolution`): running, or carrying its working copy's pending changes as
/// the newest candidate session there. The carriers are worked out once and kept until `sessions`, `workingCopies` or
/// `movedAway` change, so asking per row or per filtered session stays cheap.
extension Workspace {
	public func resolution(for session: SessionSummary) -> SessionResolution {
		SessionResolution(session, isGivenUp: givenUp(session) != nil, status: status(for: session), changes: pendingChanges(for: session), carriesChanges: carriers().contains(session.id))
	}

	/// The sessions carrying their working copy's changes. Reads the properties it depends on even when cached, so a
	/// view asking is invalidated when they change.
	func carriers() -> Set<String> {
		_ = (sessions, workingCopies, movedAway)
		if let resolutionCarriers { return resolutionCarriers }
		let candidates = sessions.filter { SessionResolution.isCandidate($0, isGivenUp: givenUp($0) != nil) }
		let carriers = SessionResolution.carriers(of: candidates) { SessionResolution.workingCopyKey($0, root: $0.cwd.flatMap { workingCopies[$0] }) }
		resolutionCarriers = carriers
		return carriers
	}
}
