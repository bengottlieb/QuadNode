import Foundation
import QuadModels

/// Whether this node, as a session's owner, would move it to another node now (docs/protocol.md §9), and the
/// moved mark it asks the app for.
extension NodeLink {
	/// The session's move availability in its live state: the app's while control is allowed, blocked while a move or
	/// takeover of it is under way.
	func liveMoveAvailability(of sessionID: String) -> SessionTakeOver? {
		guard allowsRemoteControl, let availability = moveOwner?.moveAvailability(of: sessionID) else { return nil }
		return outgoingMoves[sessionID] != nil || control.takingOver[sessionID] != nil ? .blocked(reason: SessionMoveText.busy) : availability
	}

	func mark(_ owned: OwnedMove, _ state: SessionMoveMark.State, size: UInt64) -> SessionMoveMark {
		SessionMoveMark(moveID: owned.moveID, targetNodeID: owned.recipient, targetNodeName: owned.recipientName, state: state, snapshotSize: size)
	}

	/// Why the link won't move the session to `requester` now: control off, no live follow from it, or a move or
	/// takeover other than `moving` under way.
	func moveBlocker(_ sessionID: String, requester: String, moving: UUID? = nil) -> String? {
		guard allowsRemoteControl else { return SessionMoveText.controlOff }
		guard let served = servedFollows[ServedFollow.Key(follower: requester, session: sessionID)], served.expiresAt > .now else { return SessionMoveText.notFollowing }
		if let current = control.takingOver[sessionID], current != moving { return SessionMoveText.busy }
		return nil
	}

	func availabilityBlocker(_ sessionID: String) -> String? {
		switch moveOwner?.moveAvailability(of: sessionID) {
		case .available?: nil
		case .blocked(let reason)?: reason.isEmpty ? SessionMoveText.notMovable : reason
		case nil: SessionMoveText.notMovable
		}
	}

	func capBlocker(bytes: UInt64, throughICloud: Bool) -> String? {
		if throughICloud { return bytes > followSettings.move.cloudCap ? SessionMoveText.tooLargeForICloud : nil }
		return bytes > followSettings.move.nearbyCap ? SessionMoveText.tooLarge : nil
	}
}
