import Foundation
import QuadModels

#if os(macOS)
	/// Follows a transcript another process appends to. Polls the file's size rather than using a
	/// file-system event source: the path is re-opened on every read, so replacement and truncation need
	/// no special handling, cancellation is just task cancellation, and one `stat` every 250ms is negligible.
	struct TranscriptTail {
		let url: URL
		private(set) var offset: UInt64
		private var fileNumber: Int?
		/// Bytes after the last newline: a line still being written.
		private var pending = Data()
		/// The last `readLines` found the file replaced or shortened and read it from its start.
		private(set) var didRestart = false

		/// Starts at the current end of the file (or at its start with `fromStart`).
		init(url: URL, fromStart: Bool = false) {
			self.url = url
			let info = Self.fileInfo(url)
			offset = fromStart ? 0 : info?.size ?? 0
			fileNumber = info?.number
		}

		/// Starts at `offset`, which should be the start of a line (`TranscriptLineReader`).
		init(url: URL, offset: UInt64) {
			self.init(url: url)
			self.offset = offset
		}

		/// Starts `tailBytes` before the current end (a partial first line fails to decode and is skipped).
		init(url: URL, tailBytes: UInt64) {
			self.init(url: url)
			offset -= min(offset, tailBytes)
		}

		static func stream(_ url: URL, interval: Duration = .milliseconds(250)) -> AsyncThrowingStream<TranscriptEntry, any Error> {
			AsyncThrowingStream { continuation in
				let start = TranscriptTail(url: url)
				let task = Task {
					var tail = start
					do {
						while !Task.isCancelled {
							for entry in try tail.read() { continuation.yield(entry) }
							try await Task.sleep(for: interval)
						}
						continuation.finish()
					} catch is CancellationError {
						continuation.finish()
					} catch {
						continuation.finish(throwing: error)
					}
				}
				continuation.onTermination = { _ in task.cancel() }
			}
		}

		/// Entries completed since the last read. A missing file reads as empty (it may be about to reappear);
		/// a replaced or shortened file is read again from its start.
		mutating func read() throws -> [TranscriptEntry] {
			try readLines().compactMap { try? JSONLines.decode(TranscriptEntry.self, from: $0) }
		}

		/// The raw lines completed since the last read (without their newlines, empty ones included), reading at most
		/// `maxBytes` of the file; `didRestart` says whether they start again at the file's first line.
		mutating func readLines(maxBytes: UInt64 = .max) throws -> [Data] {
			didRestart = false
			guard let info = Self.fileInfo(url) else { return [] }
			if info.number != fileNumber || info.size < offset {
				fileNumber = info.number
				offset = 0
				pending.removeAll()
				didRestart = true
			}
			guard info.size > offset, let handle = try? FileHandle(forReadingFrom: url) else { return [] }
			defer { try? handle.close() }
			try handle.seek(toOffset: offset)
			let data = try handle.read(upToCount: Int(min(info.size - offset, maxBytes))) ?? Data()
			offset += UInt64(data.count)
			pending += data
			guard let newline = pending.lastIndex(of: UInt8(ascii: "\n")) else { return [] }
			let complete = pending[..<newline]
			pending = Data(pending[(newline + 1)...])
			return complete.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false).map { Data($0) }
		}

		private static func fileInfo(_ url: URL) -> (size: UInt64, number: Int?)? {
			guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path) else { return nil }
			let size = (attributes[.size] as? NSNumber)?.uint64Value ?? 0
			return (size, (attributes[.systemFileNumber] as? NSNumber)?.intValue)
		}
	}
#endif
