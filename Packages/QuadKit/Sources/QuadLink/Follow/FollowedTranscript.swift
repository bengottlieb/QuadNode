import Foundation

/// A session on another node, as this node follows it: that node's id and its session id (`NodeSession.id`).
public struct TranscriptFollowKey: Sendable, Hashable {
	public var nodeID: String
	public var sessionID: String

	public init(nodeID: String, sessionID: String) {
		self.nodeID = nodeID
		self.sessionID = sessionID
	}
}

/// What this node has of a transcript it follows (`NodeLink.followedTranscripts`): whether the owner is sending it,
/// and what the mirror holds.
public struct FollowedTranscript: Sendable, Hashable {
	public enum Status: Sendable, Hashable {
		/// Asked the owner; nothing has arrived since.
		case connecting
		/// The owner is sending: the mirror is current.
		case live
		/// The owner can't be reached right now.
		case unreachable
		/// The owner won't send this session's transcript.
		case unavailable
	}

	public var status: Status
	/// What the mirror holds; nil while it holds nothing (or hasn't been read yet).
	public var mirror: TranscriptMirror.State?
	/// The follow goes through iCloud (the owner isn't on this network), so updates arrive seconds late.
	public var isThroughICloud = false

	public init(status: Status, mirror: TranscriptMirror.State? = nil) {
		self.status = status
		self.mirror = mirror
	}
}

/// How following behaves over the local network and through iCloud (docs/protocol.md §6–8); tests shorten the times.
public struct FollowSettings: Sendable {
	/// How often a follower re-sends its follow marker.
	public var heartbeat: Duration = .seconds(30)
	/// How long the owner serves a follow after the marker's timestamp (whole seconds on the wire, so up to 1 s less).
	public var lifetime: TimeInterval = 90
	/// How often the owner looks for new lines in a followed transcript.
	public var poll: Duration = .milliseconds(500)
	/// How much raw transcript a first follow (no cursor) gets: the most recent ~4 MB.
	public var backfillBytes = 4 << 20
	/// How long a follower waits for the owner's answer to a command before showing that none came.
	public var commandTimeout: Duration = .seconds(15)
	/// How far from the owner's clock a command's `sentAt` may be and still run (2 minutes).
	public var commandLifetime: TimeInterval = 120

	/// Through iCloud every marker is a CloudKit write: a follower rewrites it at most this often unless its cursor moved.
	public var cloudHeartbeat: Duration = .seconds(60)
	/// How long the owner serves a follow through iCloud after the marker's timestamp (three heartbeats, as over Nearby).
	public var cloudLifetime: TimeInterval = 180
	/// How often the owner looks for new lines of a transcript followed through iCloud, so lines are batched into few
	/// records.
	public var cloudPoll: Duration = .seconds(2)
	/// How much raw transcript a first follow through iCloud gets: the most recent ~1 MB.
	public var cloudBackfillBytes = 1 << 20
	/// How long a follower waits for an answer to a command sent through iCloud.
	public var cloudCommandTimeout: Duration = .seconds(60)
	/// The shortest time between two sends of pending iCloud writes.
	public var cloudSendInterval: Duration = .seconds(2)
	/// How often the requests zone is fetched without waiting for a push: `cloudRequestPoll` normally,
	/// `cloudActivePoll` while this node follows, serves or awaits an answer through iCloud.
	public var cloudRequestPoll: Duration = .seconds(30)
	public var cloudActivePoll: Duration = .seconds(3)
	/// How often a follower fetches the transfer zone while it follows through iCloud even if no feed head changed.
	public var cloudTransferPoll: Duration = .seconds(30)
	/// Anyone may delete a node-to-node record older than this (its writer is gone).
	public var cloudStaleAge: TimeInterval = 86_400
	/// Moving a session to another node.
	public var move = MoveSettings()

	public init() {}
}
