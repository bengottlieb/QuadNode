import Foundation
import QuadModels

extension GuardEngine {
	/// A block naming the node the session moved to, when it has a moved mark (pending, committed or moved). There is no
	/// send-again escape: the session continues on that node until it's reclaimed.
	public func movedDecision(sessionId: String?) -> GuardDecision? {
		guard let sessionId, let mark = store.movedMark(sessionId: sessionId) else { return nil }
		return .block(reason: SessionGuard.movedReason(to: mark.targetNodeName))
	}
}
