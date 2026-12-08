import Foundation

#if os(macOS)
	/// The owner's frozen view of a transcript for one move (docs/protocol.md §9): `[0, size)` ending at the last
	/// newline when it was taken (a line still being written isn't part of it), its SHA-256, and the file's identity, so
	/// a transcript that grew or was replaced since is noticed before the owner gives the session up.
	public struct TranscriptSnapshot: Sendable, Hashable {
		public let url: URL
		public let size: UInt64
		public let sha256: String
		let fileSize: UInt64
		let device: Int32
		let inode: UInt64

		/// Takes the snapshot; throws when the file can't be read. Blocks: call through `BlockingIO`.
		public init(of url: URL) throws {
			let info = try Self.fileInfo(url)
			let handle = try FileHandle(forReadingFrom: url)
			defer { try? handle.close() }
			let size = try Self.lineEnd(in: handle, fileSize: UInt64(info.st_size))
			guard let sha256 = try TranscriptHash.sha256(of: url, first: size) else { throw CocoaError(.fileReadCorruptFile) }
			self.url = url
			self.size = size
			self.sha256 = sha256
			fileSize = UInt64(info.st_size)
			device = info.st_dev
			inode = info.st_ino
		}

		/// Up to `count` bytes at `offset`, never past `size`.
		public func read(at offset: UInt64, count: Int) throws -> Data {
			guard offset < size, count > 0 else { return Data() }
			let handle = try FileHandle(forReadingFrom: url)
			defer { try? handle.close() }
			try handle.seek(toOffset: offset)
			return try handle.read(upToCount: Int(min(UInt64(count), size - offset))) ?? Data()
		}

		/// The SHA-256 of `[0, count)`; nil when `count` is past `size`.
		public func sha256(ofFirst count: UInt64) throws -> String? {
			guard count <= size else { return nil }
			return count == size ? sha256 : try TranscriptHash.sha256(of: url, first: count)
		}

		/// Whether the file changed since: another size (it grew, or a line was being written), or another file in its place.
		public func hasChanged() -> Bool {
			guard let info = try? Self.fileInfo(url) else { return true }
			return UInt64(info.st_size) != fileSize || fileSize != size || info.st_dev != device || info.st_ino != inode
		}

		private static func fileInfo(_ url: URL) throws -> stat {
			var info = stat()
			guard stat(url.path, &info) == 0 else { throw CocoaError(.fileReadNoSuchFile) }
			return info
		}

		/// Just past the last newline at or before `fileSize`; 0 when there's none.
		private static func lineEnd(in handle: FileHandle, fileSize: UInt64) throws -> UInt64 {
			var end = fileSize
			while end > 0 {
				let start = end - min(end, UInt64(TranscriptHash.chunkSize))
				try handle.seek(toOffset: start)
				let data = try handle.read(upToCount: Int(end - start)) ?? Data()
				if let index = data.lastIndex(of: UInt8(ascii: "\n")) { return start + UInt64(index - data.startIndex) + 1 }
				end = start
			}
			return 0
		}
	}
#endif
