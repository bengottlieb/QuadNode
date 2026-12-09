import Darwin
import Foundation
import QuadModels

#if os(macOS)
	/// One Codex session's feed file, the transcript other nodes follow (docs/protocol.md §6): `CodexTranscriptLine`s,
	/// append-only. Each refresh appends, in one write, a line for every entry that's new or differs from the last line
	/// written for its key. Opening an existing file reads those last lines back, so a relaunch appends only what changed.
	/// Blocks: call through `BlockingIO`.
	public struct CodexFeedFile: Sendable {
		public let url: URL
		/// The last line written for each entry key.
		private var written: [String: Data] = [:]

		/// Opens the file, creating it if missing; a partial last line (a write cut short) is cut off.
		public init(url: URL) throws {
			self.url = url
			if !FileManager.default.fileExists(atPath: url.path) {
				guard FileManager.default.createFile(atPath: url.path, contents: nil) else { throw CocoaError(.fileWriteUnknown) }
				return
			}
			let data = try Data(contentsOf: url)
			let complete = data.lastIndex(of: 0x0a).map { $0 + 1 } ?? data.startIndex
			if complete < data.endIndex, truncate(url.path, off_t(complete - data.startIndex)) != 0 { throw CocoaError(.fileWriteUnknown) }
			for line in data[..<complete].split(separator: 0x0a) {
				guard let entry = try? JSONDecoder().decode(JSONValue.self, from: line), let key = CodexTranscriptLine.key(of: entry) else { continue }
				written[key] = Data(line)
			}
		}

		/// Appends the entries that are new or changed; returns how many lines were written. A write that fails part-way
		/// is truncated back, so the file only ever holds whole lines.
		@discardableResult public mutating func append(_ entries: [JSONValue]) throws -> Int {
			var pending = [(key: String, line: Data)]()
			var queued = written
			for entry in entries {
				guard let key = CodexTranscriptLine.key(of: entry), let line = CodexTranscriptLine.encoded(entry), queued[key] != line else { continue }
				queued[key] = line
				pending.append((key, line))
			}
			guard !pending.isEmpty else { return 0 }
			var bytes = Data()
			for (_, line) in pending { bytes += line + [0x0a] }
			try write(bytes)
			written = queued
			return pending.count
		}

		private func write(_ bytes: Data) throws {
			let descriptor = open(url.path, O_WRONLY | O_APPEND | O_CLOEXEC)
			guard descriptor >= 0 else { throw CocoaError(.fileWriteUnknown) }
			let output = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
			defer { try? output.close() }
			var info = stat()
			guard fstat(descriptor, &info) == 0 else { throw CocoaError(.fileWriteUnknown) }
			do {
				try output.write(contentsOf: bytes)
			} catch {
				_ = ftruncate(descriptor, info.st_size)
				throw error
			}
		}
	}
#endif
