import CryptoKit
import Foundation

#if os(macOS)
	/// The receiver's temporary file for one move: `<node folder>/Moves/<moveID>.part` holds the bytes that arrive, and the
	/// SHA-256 runs over the existing copy (when the receiver has one) followed by them, so `finish()` is the hash of the
	/// transcript as it will be installed (docs/protocol.md §9).
	public actor MovedTranscriptPart {
		public nonisolated let url: URL
		private var handle: FileHandle?
		private var hasher: SHA256
		private var digest: String?
		public private(set) var written: UInt64 = 0

		/// Creates the file exclusively (a leftover of the same move id is an error), and hashes the first `existingSize`
		/// bytes of `existing` first; throws when it can't, or when that file is shorter.
		public init(at url: URL, existing: URL? = nil, existingSize: UInt64 = 0) throws {
			var hasher = SHA256()
			if let existing, existingSize > 0 {
				let source = try FileHandle(forReadingFrom: existing)
				defer { try? source.close() }
				guard try TranscriptHash.feed(&hasher, from: source, count: existingSize) else { throw MovedTranscriptWriter.Failure.changed }
			}
			try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
			let descriptor = open(url.path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
			guard descriptor >= 0 else { throw MovedTranscriptWriter.Failure.couldNotWrite }
			self.url = url
			self.hasher = hasher
			handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
		}

		/// Appends the next bytes, in order.
		public func append(_ bytes: Data) throws {
			guard let handle, digest == nil else { throw MovedTranscriptWriter.Failure.couldNotWrite }
			try handle.write(contentsOf: bytes)
			hasher.update(data: bytes)
			written += UInt64(bytes.count)
		}

		/// Flushes and closes the file; the SHA-256 (lowercase hex) of the existing copy plus every byte appended. Asked
		/// again, the same answer.
		public func finish() throws -> String {
			if let digest { return digest }
			guard let handle else { throw MovedTranscriptWriter.Failure.couldNotWrite }
			try handle.synchronize()
			try handle.close()
			self.handle = nil
			let digest = TranscriptHash.hex(hasher.finalize())
			self.digest = digest
			return digest
		}

		/// Deletes the file.
		public func discard() {
			try? handle?.close()
			handle = nil
			try? FileManager.default.removeItem(at: url)
		}
	}
#endif
