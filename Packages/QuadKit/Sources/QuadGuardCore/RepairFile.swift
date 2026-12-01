import Foundation

/// Holds one open transcript and an advisory lock until the scan and checkpoint append finish.
/// Other CLI writers need not honor the lock, so recheck identity and contents immediately before writing.
final class RepairFile {
	private let path: String
	private let handle: FileHandle
	private let original: stat

	init?(path: String) throws {
		self.path = path
		let flags = O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK
		var descriptor = open(path, O_RDWR | O_APPEND | flags)
		// Read-only transcripts can still be checked for dead ends.
		if descriptor < 0, errno == EACCES || errno == EROFS { descriptor = open(path, O_RDONLY | flags) }
		if descriptor < 0, errno == ENOENT { return nil }
		guard descriptor >= 0 else { throw POSIXError(.init(rawValue: errno) ?? .EIO) }
		handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
		var info = stat()
		guard flock(descriptor, LOCK_EX) == 0, fstat(descriptor, &info) == 0, info.st_mode & S_IFMT == S_IFREG else {
			throw CocoaError(.fileReadUnknown)
		}
		original = info
	}

	func lines(limit: UInt64) throws -> [Data] {
		try TranscriptTailReader.lines(handle: handle, from: 0, to: UInt64(original.st_size), limit: limit)
	}

	var isUnchanged: Bool {
		var current = stat()
		guard lstat(path, &current) == 0 else { return false }
		return current.st_dev == original.st_dev && current.st_ino == original.st_ino
			&& current.st_size == original.st_size && current.st_mtimespec.tv_sec == original.st_mtimespec.tv_sec
			&& current.st_mtimespec.tv_nsec == original.st_mtimespec.tv_nsec
	}

	func appendIfUnchanged(_ line: Data) throws -> Bool {
		var bytes = line + Data([10])
		if original.st_size > 0 {
			try handle.seek(toOffset: UInt64(original.st_size - 1))
			guard let last = try handle.read(upToCount: 1), last.count == 1 else { return false }
			if last.first != 10 { bytes.insert(10, at: bytes.startIndex) }
		}
		guard isUnchanged else { return false }
		return bytes.withUnsafeBytes { write(handle.fileDescriptor, $0.baseAddress, $0.count) } == bytes.count
	}
}
