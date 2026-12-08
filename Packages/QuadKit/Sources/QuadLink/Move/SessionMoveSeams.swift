import Foundation
import QuadModels

/// What the app does for a move as the session's owner (`NodeLink.moveOwner`, docs/protocol.md §9): the link
/// knows nothing of the filesystem or the guard. "Owner" is whoever holds the session now, so a reclaim uses the same
/// seam on the node giving it back.
@MainActor public protocol SessionMoveOwner: AnyObject {
	/// Whether the session can move now (guard active, idle, quiet; a hosted one with nothing running, pending or
	/// sending; the installed guard helper current), or why not; nil when it isn't a session this node can move.
	/// Read inside the live-state watch, so it should be observable.
	func moveAvailability(of sessionID: String) -> SessionTakeOver?
	/// The offer for a `prepare` (size, branch, `git status`, working directory, project root, and the SHA-256 of the
	/// first `existingSize` bytes when given); its availability is the app's, the link may still block it. Nil when
	/// the session isn't here.
	func moveOffer(for sessionID: String, existingSize: UInt64?) async -> SessionMoveOffer?
	/// A byte snapshot of the transcript: `[0, size)` ending at a newline, with its SHA-256.
	func openMoveSnapshot(of sessionID: String) async throws -> any SessionMoveSnapshot
	/// Writes (or rewrites: renewing a pending lease) the session's moved mark.
	func writeMovedMark(_ mark: SessionMoveMark, for sessionID: String) async throws
	/// Removes the session's moved mark if it's this move's.
	func clearMovedMark(for sessionID: String, moveID: UUID) async
	/// Stops this node's own hosted session of it, if any (as Reload does), before `commit` goes out.
	func stopHostedSession(_ sessionID: String) async
	/// The session moved away: stop publishing it.
	func unpublishMovedSession(_ sessionID: String)
}

/// The owner's frozen view of a transcript for one move (`SessionMoveOwner.openMoveSnapshot(of:)`).
public protocol SessionMoveSnapshot: Sendable {
	/// The snapshot's size: the move's bytes end here.
	var size: UInt64 { get }
	/// The SHA-256 (lowercase hex) of `[0, size)`.
	var sha256: String { get }
	/// Up to `count` bytes at `offset` (never past `size`).
	func read(at offset: UInt64, count: Int) async throws -> Data
	/// The SHA-256 (lowercase hex) of `[0, count)`; nil when `count` is past `size`.
	func sha256(ofFirst count: UInt64) async throws -> String?
	/// Whether the file changed since the snapshot (grew, or another file took its place).
	func hasGrown() async -> Bool
}

/// The owner's moved mark as the link asks for it; the app writes the guard's `MovedMark` from it.
public struct SessionMoveMark: Sendable, Hashable {
	public enum State: Sendable, Hashable {
		case pending
		case committed
		case moved
	}

	public var moveID: UUID
	public var targetNodeID: String
	public var targetNodeName: String
	public var state: State
	public var snapshotSize: UInt64

	public init(moveID: UUID, targetNodeID: String, targetNodeName: String, state: State, snapshotSize: UInt64) {
		self.moveID = moveID
		self.targetNodeID = targetNodeID
		self.targetNodeName = targetNodeName
		self.state = state
		self.snapshotSize = snapshotSize
	}
}

/// What the app does for a move as the receiver (`NodeLink.moveReceiver`).
@MainActor public protocol SessionMoveReceiver: AnyObject {
	/// This node's own copy of the session's transcript (size and SHA-256), if it has one: only the bytes after it move.
	func existingCopy(of sessionID: String) async -> SessionMoveCopy?
	/// Somewhere to put the move's bytes (`<node folder>/Moves/<moveID>.part`), holding `existing` first when given.
	func openSink(for move: IncomingMove, existing: SessionMoveCopy?) async throws -> any SessionMoveSink
	/// Installs the verified transcript (exclusive create, or append onto the existing copy); throws with a reason
	/// for the user, which goes to the owner as `abort`.
	func install(_ move: IncomingMove, from sink: any SessionMoveSink) async throws
	/// Continues the installed session here (`--resume`); its failure is the app's to show.
	func resume(_ move: IncomingMove) async
	/// Deletes leftover `.part` files of earlier launches.
	func removeLeftoverParts() async
}

/// The receiver's temporary file for one move (`SessionMoveReceiver.openSink(for:existing:)`).
public protocol SessionMoveSink: Sendable {
	/// Appends the next bytes, in order.
	func append(_ bytes: Data) async throws
	/// The SHA-256 (lowercase hex) of the whole transcript as it would be installed (the existing copy plus every byte
	/// appended).
	func finish() async throws -> String
	/// Deletes the temporary file.
	func discard() async
}
