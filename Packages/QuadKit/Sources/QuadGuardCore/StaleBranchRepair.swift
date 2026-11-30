import Foundation

/// Repairs the dead end a refused prompt leaves behind (see `StaleBranch`) by appending one corrective
/// `last-prompt` checkpoint that points at the newest row of the branch holding the newer turns; the
/// CLI's `--resume` then loads that branch. The only write QuadNode makes to a transcript: append-only,
/// a single complete line in one `write()`, and only when the dead end is positively detected.
public enum StaleBranchRepair {
	public enum Outcome: Sendable, Hashable {
		/// No dead end found: the file wasn't touched.
		case notNeeded
		/// The checkpoint line was appended, pointing at this leaf.
		case repaired(leafUuid: String)
		/// A dead end was found but the line couldn't be appended (completely).
		case failed
	}

	/// At most this many bytes from the transcript's end are read.
	public static let scanLimit: UInt64 = 8 << 20

	/// Checks the transcript at `path` and appends the corrective checkpoint if it ends in a dead end.
	public static func repairIfNeeded(path: String, sessionId: String, scanLimit: UInt64 = scanLimit) -> Outcome {
		guard let snapshot = TranscriptSnapshot.of(path) else { return .notNeeded }
		// A small tail first; the full scan only when the transcript ends with a refused-prompt notice.
		guard StaleBranch.endsWithRefusedNotice(TranscriptTailReader.lines(path: path, from: 0, to: snapshot.size, limit: 64 << 10)) else { return .notNeeded }
		let lines = TranscriptTailReader.lines(path: path, from: 0, to: snapshot.size, limit: scanLimit)
		guard let leaf = StaleBranch.newerLeaf(tail: lines), let line = checkpointLine(leafUuid: leaf, sessionId: sessionId) else { return .notNeeded }
		return append(line, to: path) ? .repaired(leafUuid: leaf) : .failed
	}

	/// `{"type":"last-prompt","leafUuid":…,"sessionId":…}` (the shape the CLI writes, `type` first), no newline.
	static func checkpointLine(leafUuid: String, sessionId: String) -> Data? {
		let encoder = JSONEncoder()
		guard let leaf = try? encoder.encode(leafUuid), let session = try? encoder.encode(sessionId) else { return nil }
		return Data(#"{"type":"last-prompt","leafUuid":"#.utf8) + leaf + Data(#","sessionId":"#.utf8) + session + Data("}".utf8)
	}

	/// Appends `line` plus "\n" (preceded by "\n" if the file doesn't end with one) in a single `write()`
	/// on an `O_APPEND` descriptor. Never creates, truncates or rewrites the file.
	static func append(_ line: Data, to path: String) -> Bool {
		let fd = open(path, O_WRONLY | O_APPEND | O_CLOEXEC | O_NOFOLLOW)
		guard fd >= 0 else { return false }
		defer { close(fd) }
		var bytes = line + Data("\n".utf8)
		if !endsWithNewline(path: path) { bytes = Data("\n".utf8) + bytes }
		let written = bytes.withUnsafeBytes { write(fd, $0.baseAddress, $0.count) }
		return written == bytes.count
	}

	/// Whether the file is empty or its last byte is "\n".
	private static func endsWithNewline(path: String) -> Bool {
		guard let handle = FileHandle(forReadingAtPath: path) else { return true }
		defer { try? handle.close() }
		guard let end = try? handle.seekToEnd(), end > 0 else { return true }
		guard (try? handle.seek(toOffset: end - 1)) != nil, let last = try? handle.read(upToCount: 1) else { return true }
		return last.first == UInt8(ascii: "\n")
	}
}
