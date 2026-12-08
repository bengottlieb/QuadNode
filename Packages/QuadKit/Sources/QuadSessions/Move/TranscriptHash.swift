import CryptoKit
import Foundation

/// SHA-256 (lowercase hex) of a transcript's first bytes, read in chunks, for moving a session (docs/protocol.md §9).
public enum TranscriptHash {
	static let chunkSize = 1 << 20

	/// The SHA-256 of `[0, count)` of the file; nil when it's shorter than `count`. Throws when it can't be read. Blocks:
	/// call through `BlockingIO`.
	public static func sha256(of url: URL, first count: UInt64) throws -> String? {
		let handle = try FileHandle(forReadingFrom: url)
		defer { try? handle.close() }
		var hasher = SHA256()
		guard try feed(&hasher, from: handle, count: count) else { return nil }
		return hex(hasher.finalize())
	}

	/// Feeds `count` bytes from the handle's current offset; false when the file ends first.
	static func feed(_ hasher: inout SHA256, from handle: FileHandle, count: UInt64) throws -> Bool {
		var left = count
		while left > 0 {
			guard let data = try handle.read(upToCount: Int(min(left, UInt64(chunkSize)))), !data.isEmpty else { return false }
			hasher.update(data: data)
			left -= UInt64(data.count)
		}
		return true
	}

	static func hex(_ digest: SHA256.Digest) -> String {
		digest.map { String(format: "%02x", $0) }.joined()
	}
}
