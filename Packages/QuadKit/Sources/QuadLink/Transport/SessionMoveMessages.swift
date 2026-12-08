import Foundation
import Nearby
import QuadModels

/// One step of a move (docs/protocol.md §9): the bytes of `SessionMove.encoded()`. A node that predates moving
/// hasn't registered this kind: Nearby fails to decode it, reports an error event and keeps the connection.
public struct SessionMoveMessage: NearbyMessage {
	public static let kind = "quadnode.move"
	public static let currentVersion = 1

	public var version: Int
	public var move: Data

	public init(move: Data, version: Int = SessionMoveMessage.currentVersion) {
		self.version = version
		self.move = move
	}
}

/// A moving transcript's bytes: the bytes of `SessionMoveChunk.encoded()` (`SessionMoveChunk.nearby`, 256 KiB raw at
/// most, so it fits a frame even incompressible).
public struct SessionMoveChunkMessage: NearbyMessage {
	public static let kind = "quadnode.moveChunk"
	public static let currentVersion = 1

	public var version: Int
	public var chunk: Data

	public init(chunk: Data, version: Int = SessionMoveChunkMessage.currentVersion) {
		self.version = version
		self.chunk = chunk
	}
}
