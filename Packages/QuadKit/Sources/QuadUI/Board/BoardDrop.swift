import Foundation
import QuadSessions

/// Dropping cards on the status board. Only the done flag is user-set (the other columns are derived), so Done
/// takes cards from the other columns and the other columns take cards from Done. Unresolved takes nothing: it's
/// worked out from the session's state, not a flag a drop could set.
extension SessionMetadataStore {
	/// The dragged ids a drop on `target` would change: those whose done flag differs from the target's.
	public func boardDropChanges(_ ids: [String], onto target: SessionBoardStatus) -> [String] {
		guard target != .unresolved else { return [] }
		return ids.filter { metadata(for: $0).isDone != (target == .done) }
	}

	/// Marks the dropped sessions done (on Done) or not done (elsewhere); false when nothing changed.
	@discardableResult public func applyBoardDrop(_ ids: [String], onto target: SessionBoardStatus, now: Date = .now) -> Bool {
		let changes = boardDropChanges(ids, onto: target)
		for id in changes { toggleDone(id, now: now) }
		return !changes.isEmpty
	}
}
