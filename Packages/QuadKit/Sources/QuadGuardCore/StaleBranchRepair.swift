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
		/// The transcript could not be checked consistently or a needed checkpoint could not be appended.
		case failed
	}

	/// At most this many bytes from the transcript's end are read.
	public static let scanLimit: UInt64 = 8 << 20

	/// Checks the transcript at `path` and appends the corrective checkpoint if it ends in a dead end.
	public static func repairIfNeeded(path: String, sessionId: String, scanLimit: UInt64 = scanLimit) -> Outcome {
		do {
			guard let file = try RepairFile(path: path) else { return .notNeeded }
			return try repair(file, sessionId: sessionId, scanLimit: scanLimit)
		} catch {
			return .failed
		}
	}

	static func repair(_ file: RepairFile, sessionId: String, scanLimit: UInt64) throws -> Outcome {
		let quick = try file.lines(limit: 64 << 10)
		if StaleBranch.endsWithRefusedNotice(quick), let leaf = StaleBranch.newerLeaf(tail: try file.lines(limit: scanLimit)) {
			guard let line = checkpointLine(leafUuid: leaf, sessionId: sessionId), try file.appendIfUnchanged(line) else { return .failed }
			return .repaired(leafUuid: leaf)
		}
		return file.isUnchanged ? .notNeeded : .failed
	}

	/// `{"type":"last-prompt","leafUuid":…,"sessionId":…}` (the shape the CLI writes, `type` first), no newline.
	static func checkpointLine(leafUuid: String, sessionId: String) -> Data? {
		let encoder = JSONEncoder()
		guard let leaf = try? encoder.encode(leafUuid), let session = try? encoder.encode(sessionId) else { return nil }
		return Data(#"{"type":"last-prompt","leafUuid":"#.utf8) + leaf + Data(#","sessionId":"#.utf8) + session + Data("}".utf8)
	}
}
