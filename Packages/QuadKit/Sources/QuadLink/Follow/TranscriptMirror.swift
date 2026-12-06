import Foundation

/// This node's copies of transcripts it follows on other nodes (docs/protocol.md §6): per followed session, its raw
/// lines in `<directory>/<node id>/<session id>.jsonl` (exactly the owner's lines from `firstLine` on, oversized ones
/// shrunk) and its bookkeeping in `<session id>.json`. The app keeps them in its node folder in Application Support,
/// never in `~/.claude`. Only `NodeLink` writes (one operation at a time); readers see whole lines only. Blocking file
/// I/O: call off the main actor.
public struct TranscriptMirror: Sendable {
	/// Mirrors not touched for this long are deleted when sharing starts (`prune(now:)`): 30 days.
	public static let retention: TimeInterval = 30 * 86_400

	/// What a mirror holds.
	public struct State: Codable, Sendable, Hashable {
		/// The owner's line index of the mirror's first line; above 0 when earlier history wasn't loaded.
		public var firstLine: Int
		/// The owner's line index of the next line the mirror needs: the follower's cursor.
		public var nextLine: Int
		/// The size of the lines file this state describes; another size means it must be counted again.
		var byteCount: Int
		/// When the owner last sent a chunk (lines or "you're current").
		public var updatedAt: Date
	}

	public let directory: URL

	public init(directory: URL) {
		self.directory = directory
	}

	/// The mirror's bookkeeping, nil when it holds nothing. When the lines file doesn't match it (a write cut short),
	/// a partial last line is cut off and the lines are counted again.
	public func state(of key: TranscriptFollowKey) -> State? {
		let decoder = JSONDecoder()
		decoder.dateDecodingStrategy = .iso8601
		guard let data = try? Data(contentsOf: stateURL(key)), var state = try? decoder.decode(State.self, from: data) else { return nil }
		let url = linesURL(key)
		let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.intValue ?? 0
		guard size != state.byteCount else { return state }
		let lines = (try? Data(contentsOf: url)) ?? Data()
		let complete = lines.lastIndex(of: UInt8(ascii: "\n")).map { $0 + 1 } ?? 0
		if complete < lines.count, let handle = try? FileHandle(forWritingTo: url) {
			try? handle.truncate(atOffset: UInt64(complete))
			try? handle.close()
		}
		state.nextLine = state.firstLine + lines.prefix(complete).count { $0 == UInt8(ascii: "\n") }
		state.byteCount = complete
		try? save(state, for: key)
		return state
	}

	/// The whole lines after byte `offset` of the mirror, and the offset after them.
	public func lines(of key: TranscriptFollowKey, from offset: Int) -> (lines: [Data], end: Int) {
		guard let handle = try? FileHandle(forReadingFrom: linesURL(key)) else { return ([], offset) }
		defer { try? handle.close() }
		guard (try? handle.seek(toOffset: UInt64(offset))) != nil, let data = try? handle.readToEnd(), let newline = data.lastIndex(of: UInt8(ascii: "\n")) else { return ([], offset) }
		let lines = data[..<newline].split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false).map { Data($0) }
		return (lines, offset + newline + 1)
	}

	func linesURL(_ key: TranscriptFollowKey) -> URL {
		folder(key).appending(path: Self.fileName(key.sessionID) + ".jsonl")
	}

	func stateURL(_ key: TranscriptFollowKey) -> URL {
		folder(key).appending(path: Self.fileName(key.sessionID) + ".json")
	}

	func folder(_ key: TranscriptFollowKey) -> URL {
		directory.appending(path: Self.fileName(key.nodeID), directoryHint: .isDirectory)
	}

	func save(_ state: State, for key: TranscriptFollowKey) throws {
		let encoder = JSONEncoder()
		encoder.dateEncodingStrategy = .iso8601
		try encoder.encode(state).write(to: stateURL(key), options: .atomic)
	}

	/// An id as a file name: letters, digits, `-` and `_` kept, anything else `_`.
	static func fileName(_ id: String) -> String {
		String(id.map { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") ? $0 : "_" })
	}
}
