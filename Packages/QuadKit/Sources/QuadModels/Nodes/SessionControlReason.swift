import Foundation

/// Why a session on another node can't be controlled from here (`SessionLiveState.reason`), or why its owner refused a
/// command (`SessionCommandResult`) (docs/protocol.md §7). A raw value, so one a newer version sends is kept as it came.
public struct SessionControlReason: RawRepresentable, Codable, Sendable, Hashable {
	public var rawValue: String

	public init(rawValue: String) {
		self.rawValue = rawValue
	}

	/// The session isn't hosted in QuadNode on its node: another app runs it, or nothing does.
	public static let notHosted = Self(rawValue: "notHosted")
	/// Control from other Macs is turned off on the owning node.
	public static let controlOff = Self(rawValue: "controlOff")
	/// The hosted session's process isn't running.
	public static let notRunning = Self(rawValue: "notRunning")
	/// The sender has no live follow of the session, so it isn't looking at the current state.
	public static let notFollowing = Self(rawValue: "notFollowing")
	/// Sent more than the owner's command lifetime (2 minutes) away from the owner's clock.
	public static let expired = Self(rawValue: "expired")
	/// The hosted session is still sending an earlier prompt.
	public static let busy = Self(rawValue: "busy")
	public static let emptyPrompt = Self(rawValue: "emptyPrompt")
	/// The approval answered isn't the first one waiting (any more).
	public static let notWaiting = Self(rawValue: "notWaiting")
	/// A decision another node may not make: one that would persist a permission rule.
	public static let notAllowed = Self(rawValue: "notAllowed")
	/// An interrupt while no turn is running.
	public static let noTurn = Self(rawValue: "noTurn")
	/// The owner wouldn't (or couldn't) continue a session another app has open in QuadNode for a `takeOverPrompt`;
	/// the result's detail is why, in the owner's words.
	public static let takeOverRefused = Self(rawValue: "takeOverRefused")
	/// A `reload` for a hosted session no other app has continued since its last prompt: nothing to catch up on.
	public static let upToDate = Self(rawValue: "upToDate")
	/// The owner couldn't restart the hosted session for a `reload`; the result's detail is why, in the owner's words.
	public static let reloadFailed = Self(rawValue: "reloadFailed")
	/// A command kind the owner doesn't know.
	public static let unknownCommand = Self(rawValue: "unknownCommand")
	/// Set by the follower, never sent: the command is too big for an iCloud request record (docs/protocol.md §8).
	public static let tooLong = Self(rawValue: "tooLong")
}
