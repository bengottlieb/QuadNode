import Foundation

extension SessionMoveChunk {
	/// Raw bytes per chunk over Nearby (256 KiB): even incompressible, its message fits a frame.
	public static let nearbyRawBytes = 256 << 10
	/// Raw bytes a chunk over iCloud starts from (512 KiB), halved while its record payload is too big.
	public static let cloudRawBytes = 512 << 10
	/// A chunk's encoded size (its record's `payload`) stays under this over iCloud, below CloudKit's 1 MB record limit.
	public static let cloudPayloadLimit = 900_000

	/// The next chunk over Nearby: the first `nearbyRawBytes` of `bytes`, which start at `offset` in the owner's file.
	public static func nearby(moveID: UUID, offset: UInt64, totalSize: UInt64, bytes: Data) -> SessionMoveChunk {
		SessionMoveChunk(moveID: moveID, offset: offset, totalSize: totalSize, bytes: Data(bytes.prefix(nearbyRawBytes)))
	}

	/// The next chunk over iCloud: the first `cloudRawBytes` of `bytes`, halved until the encoded chunk is under
	/// `payloadLimit` (at least one byte is always carried when there is one).
	public static func cloud(moveID: UUID, offset: UInt64, totalSize: UInt64, bytes: Data, payloadLimit: Int = cloudPayloadLimit) -> SessionMoveChunk {
		var count = min(bytes.count, cloudRawBytes)
		while true {
			let chunk = SessionMoveChunk(moveID: moveID, offset: offset, totalSize: totalSize, bytes: Data(bytes.prefix(count)))
			guard count > 1, ((try? chunk.encoded())?.count ?? Int.max) >= payloadLimit else { return chunk }
			count /= 2
		}
	}
}
