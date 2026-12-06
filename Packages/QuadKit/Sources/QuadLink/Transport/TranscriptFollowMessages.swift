import Foundation
import Nearby
import QuadModels

/// A follow marker on the wire: the bytes of `TranscriptFollow.encoded()` (docs/protocol.md §6).
public struct TranscriptFollowMessage: NearbyMessage {
	public static let kind = "quadnode.follow"
	public static let currentVersion = 1

	public var version: Int
	public var follow: Data

	public init(follow: Data, version: Int = TranscriptFollowMessage.currentVersion) {
		self.version = version
		self.follow = follow
	}
}

/// Transcript lines on the wire: the bytes of `TranscriptChunk.encoded()`, sized by `TranscriptChunk.forNearby` to fit
/// `NodeSnapshotMessage.wireByteBudget`.
public struct TranscriptChunkMessage: NearbyMessage {
	public static let kind = "quadnode.transcript"
	public static let currentVersion = 1

	public var version: Int
	public var chunk: Data

	public init(chunk: Data, version: Int = TranscriptChunkMessage.currentVersion) {
		self.version = version
		self.chunk = chunk
	}
}

/// The owner won't serve a follow: the bytes of `TranscriptUnavailable.encoded()`.
public struct TranscriptUnavailableMessage: NearbyMessage {
	public static let kind = "quadnode.transcriptUnavailable"
	public static let currentVersion = 1

	public var version: Int
	public var unavailable: Data

	public init(unavailable: Data, version: Int = TranscriptUnavailableMessage.currentVersion) {
		self.version = version
		self.unavailable = unavailable
	}
}
