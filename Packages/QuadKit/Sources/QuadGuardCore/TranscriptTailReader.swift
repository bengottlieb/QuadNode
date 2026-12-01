import Foundation

/// A transcript's size and identity at one moment (one `stat`, no reading).
public struct TranscriptSnapshot: Sendable, Hashable {
	public var size: UInt64
	public var inode: UInt64

	public init(size: UInt64, inode: UInt64) {
		self.size = size
		self.inode = inode
	}

	/// Nil when the file doesn't exist (yet) or isn't a regular file.
	public static func of(_ path: String) -> TranscriptSnapshot? {
		var info = stat()
		guard stat(path, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG else { return nil }
		return TranscriptSnapshot(size: UInt64(info.st_size), inode: UInt64(info.st_ino))
	}
}

/// Reads only the part of a transcript appended after an offset, never the whole file.
enum TranscriptTailReader {
	/// The complete lines in `offset..<end`, at most `limit` bytes from the end (a cut first line is dropped).
	static func lines(path: String, from offset: UInt64, to end: UInt64, limit: UInt64) -> [Data] {
		guard end > offset, let handle = FileHandle(forReadingAtPath: path) else { return [] }
		defer { try? handle.close() }
		return (try? lines(handle: handle, from: offset, to: end, limit: limit)) ?? []
	}

	static func lines(handle: FileHandle, from offset: UInt64, to end: UInt64, limit: UInt64) throws -> [Data] {
		guard end > offset, limit > 0 else { return [] }
		let start = max(offset, end > limit ? end - limit : 0)
		try handle.seek(toOffset: start)
		let length = Int(end - start)
		guard let data = try handle.read(upToCount: length), data.count == length else { throw CocoaError(.fileReadUnknown) }
		var lines = data.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: true).map { Data($0) }
		if start > offset, !lines.isEmpty { lines.removeFirst() }
		return lines
	}
}
