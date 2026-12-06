import Foundation
import Nearby
import QuadModels

/// A followed session's live state on the wire: the bytes of `SessionLiveState.encoded()`, fitted by
/// `encodedForNearby()` (docs/protocol.md §7).
public struct SessionLiveStateMessage: NearbyMessage {
	public static let kind = "quadnode.liveState"
	public static let currentVersion = 1

	public var version: Int
	public var state: Data

	public init(state: Data, version: Int = SessionLiveStateMessage.currentVersion) {
		self.version = version
		self.state = state
	}
}

/// A command for a session's owner: the bytes of `SessionCommand.encoded()`.
public struct SessionCommandMessage: NearbyMessage {
	public static let kind = "quadnode.command"
	public static let currentVersion = 1

	public var version: Int
	public var command: Data

	public init(command: Data, version: Int = SessionCommandMessage.currentVersion) {
		self.version = version
		self.command = command
	}
}

/// The owner's answer to a command: the bytes of `SessionCommandResult.encoded()`.
public struct SessionCommandResultMessage: NearbyMessage {
	public static let kind = "quadnode.commandResult"
	public static let currentVersion = 1

	public var version: Int
	public var result: Data

	public init(result: Data, version: Int = SessionCommandResultMessage.currentVersion) {
		self.version = version
		self.result = result
	}
}
