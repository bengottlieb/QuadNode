import Foundation
import QuadModels

extension TranscriptMirror {
	/// What `append(_:to:now:)` did with a chunk.
	public enum AppendResult: Sendable, Hashable {
		/// New lines were added.
		case appended(State)
		/// Nothing new (an empty chunk, or lines already held); the mirror is current as of now.
		case unchanged(State)
		/// The chunk starts after the mirror's next line (or, for an empty mirror, not at the follow's first line): it was
		/// dropped, and the follower should send its real cursor (`state?.nextLine`).
		case gap(State?)
		/// The chunk couldn't be read or written.
		case rejected
	}

	/// Appends the chunk's lines the mirror doesn't hold yet, as whole lines in one write, only when the chunk continues
	/// the mirror; lines already held are skipped.
	public func append(_ chunk: TranscriptChunk, to key: TranscriptFollowKey, now: Date = .now) -> AppendResult {
		let current = state(of: key)
		guard let lines = try? chunk.lines() else { return .rejected }
		var state: State
		if let current {
			guard chunk.startLine <= current.nextLine else { return .gap(current) }
			state = current
		} else {
			guard chunk.startLine == chunk.firstLine else { return .gap(nil) }
			state = State(firstLine: chunk.firstLine, nextLine: chunk.startLine, byteCount: 0, updatedAt: now)
		}
		let fresh = lines.dropFirst(state.nextLine - chunk.startLine)
		do {
			try FileManager.default.createDirectory(at: folder(key), withIntermediateDirectories: true)
			if !fresh.isEmpty {
				var data = Data(fresh.joined(separator: [UInt8(ascii: "\n")]))
				data.append(UInt8(ascii: "\n"))
				try write(data, appendingTo: linesURL(key))
				state.nextLine += fresh.count
				state.byteCount += data.count
			}
			state.updatedAt = now
			try save(state, for: key)
		} catch {
			return .rejected
		}
		return fresh.isEmpty ? .unchanged(state) : .appended(state)
	}

	/// Deletes every mirror whose files weren't modified within `retention`, and node folders left empty.
	public func prune(now: Date = .now) {
		let manager = FileManager.default
		let keys: [URLResourceKey] = [.contentModificationDateKey]
		for folder in (try? manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? [] {
			let files = (try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys)) ?? []
			let byName = Dictionary(grouping: files) { $0.deletingPathExtension().lastPathComponent }
			for group in byName.values {
				let touched = group.compactMap { try? $0.resourceValues(forKeys: Set(keys)).contentModificationDate }.max() ?? .distantPast
				if now.timeIntervalSince(touched) > Self.retention { group.forEach { try? manager.removeItem(at: $0) } }
			}
			if (try? manager.contentsOfDirectory(atPath: folder.path))?.isEmpty == true { try? manager.removeItem(at: folder) }
		}
	}

	private func write(_ data: Data, appendingTo url: URL) throws {
		if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
		let handle = try FileHandle(forWritingTo: url)
		defer { try? handle.close() }
		try handle.seekToEnd()
		try handle.write(contentsOf: data)
	}
}
