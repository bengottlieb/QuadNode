import Foundation

/// How moving a session behaves (`FollowSettings.move`, docs/protocol.md §9); tests shorten the times and caps.
public struct MoveSettings: Sendable {
	/// How long the owner's pending mark lives without an ack; each ack renews it. On expiry the owner clears it.
	public var lease: Duration = .seconds(120)
	/// How long the receiver waits without progress before giving up: over the local network, and through iCloud.
	public var stallTimeout: Duration = .seconds(60)
	public var cloudStallTimeout: Duration = .seconds(180)
	/// How long the receiver keeps a verified transfer, re-sending `received`, while no `commit` comes.
	public var commitWait: Duration = .seconds(86_400)
	/// How often leases and stalls are checked.
	public var tick: Duration = .seconds(1)
	/// How far ahead of the receiver's acked offset the owner sends: bytes over the local network, records through iCloud.
	public var nearbyWindow: UInt64 = 8 << 20
	public var cloudWindow = 8
	/// The most bytes one move carries: over the local network, and through iCloud.
	public var nearbyCap: UInt64 = 1 << 30
	public var cloudCap: UInt64 = 256 << 20

	public init() {}
}

/// The link's own reasons for refusing or ending a move, as the receiver shows them (the app's availability has its own,
/// `MoveSessionText` in QuadUI).
public enum SessionMoveText {
	public static let controlOff = "Control from other Macs is turned off on that Mac."
	public static let notFollowing = "This Mac isn't following that session right now. Open it and try again."
	public static let busy = "That session is already being moved or taken over."
	public static let notMovable = "That session can't be moved."
	public static let differentCopy = "A different copy of this session exists on this Mac."
	public static let tooLargeForICloud = "This session is too large to move through iCloud. Connect both Macs to the same network."
	public static let tooLarge = "This session is too large to move."
	public static let changed = "The session changed on that Mac while it was moving. Try again."
	public static let mismatch = "The copy that arrived didn't match. Nothing changed on either Mac."
	public static let stalled = "The move stopped. Nothing changed on either Mac."
	public static let leaseExpired = "The move stopped before it finished. Nothing changed on either Mac."
	public static let unreachable = "That Mac can't be reached."
	public static let cancelled = "The move was cancelled."
	public static let couldNotWrite = "The session couldn't be saved on this Mac."
	public static let couldNotRead = "The session couldn't be read on that Mac."
	public static let couldNotMark = "That Mac couldn't hand the session over."
}
