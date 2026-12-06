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

	public init(status: Status, mirror: TranscriptMirror.State? = nil) {
		self.status = status
		self.mirror = mirror
	}
}

/// How following behaves; tests shorten the times.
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

	public init() {}
}

/// A follow this node serves as a session's owner (`NodeLink+Serving.swift`).
struct ServedFollow {
	struct Key: Hashable {
		var follower: String
		var session: String
	}

	/// Tells a replaced feed's late updates apart from the current one's.
	let generation: Int
	var expiresAt: Date
	/// The latest cursor the follower sent.
	var acknowledged: Int?
	/// The first line the feed sends and the line after the last one sent; nil until the first chunk goes out.
	var firstLine: Int?
	var sentThrough: Int?
	var feed: Task<Void, Never>?

	/// Whether a marker with `cursor` should restart the feed there: the follower holds more than was sent, or less than
	/// the feed started at (it held something else than the feed assumed), or it's behind what was sent and hasn't moved
	/// since its last marker (a chunk was lost). A cursor between the last one and what was sent is an ack.
	func needsRestart(at cursor: Int?) -> Bool {
		guard let firstLine, let sentThrough else { return false }
		let held = cursor ?? -1
		return held > sentThrough || held < firstLine || (held < sentThrough && held <= (acknowledged ?? -1))
	}
}
