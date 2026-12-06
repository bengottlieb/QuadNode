import Foundation

#if os(macOS)
	/// Reads a session's transcript as numbered raw lines for a node following it (docs/protocol.md §6): starts at a line
	/// index (or, with no cursor, far enough back that at most `backfillBytes` of complete lines remain), then returns the
	/// complete lines appended since the last read, never a partial trailing line. Built on `TranscriptTail`, so it polls
	/// the same way and starts over at line 0 if the file is replaced or shortened. Line indexes count every
	/// newline-terminated line from 0, empty ones included. Reads the file: call off the main actor.
	public struct TranscriptLineReader: Sendable {
		/// The line this reader started at.
		public let firstLine: Int
		/// The index of the next line `read()` returns.
		public private(set) var nextLine: Int
		private var tail: TranscriptTail

		/// Opens `url` at line `cursor` (or at the last complete line when the file has fewer lines), or with a nil cursor
		/// at the first line after which at most `backfillBytes` of complete lines remain.
		public init(url: URL, cursor: Int?, backfillBytes: Int) throws {
			let data = try Data(contentsOf: url, options: .alwaysMapped)
			let start = cursor.map { LineScan.start(ofLine: $0, in: data) } ?? LineScan.backfillStart(in: data, maxBytes: backfillBytes)
			firstLine = start.line
			nextLine = start.line
			tail = TranscriptTail(url: url, offset: UInt64(start.offset))
		}

		/// The complete lines written since the last read (at most about `maxBytes` of the file per call); they start at
		/// `nextLine - count`.
		public mutating func read(maxBytes: Int = 4 << 20) throws -> [Data] {
			let lines = try tail.readLines(maxBytes: UInt64(max(maxBytes, 1)))
			if tail.didRestart { nextLine = 0 }
			nextLine += lines.count
			return lines
		}
	}

	/// Finding line starts in a transcript's bytes.
	enum LineScan {
		/// Where line `target` starts: just after the `target`-th newline. A file with fewer complete lines starts at the end
		/// of its last complete line, with that line count.
		static func start(ofLine target: Int, in data: Data) -> (line: Int, offset: Int) {
			data.withUnsafeBytes { buffer in
				guard let base = buffer.baseAddress else { return (0, 0) }
				var line = 0
				var offset = 0
				while line < target, let found = memchr(base.advanced(by: offset), 0x0A, buffer.count - offset) {
					offset = base.distance(to: UnsafeRawPointer(found)) + 1
					line += 1
				}
				return (line, offset)
			}
		}

		/// The first line starting at or after `maxBytes` before the end of the last complete line, and its index; the last
		/// complete line when it alone is longer than that.
		static func backfillStart(in data: Data, maxBytes: Int) -> (line: Int, offset: Int) {
			data.withUnsafeBytes { buffer in
				guard let base = buffer.baseAddress, let last = buffer.lastIndex(of: 0x0A), last + 1 > maxBytes else { return (0, 0) }
				let from = last - maxBytes
				guard let found = memchr(base.advanced(by: from), 0x0A, last + 1 - from) else { return (0, 0) }
				var offset = base.distance(to: UnsafeRawPointer(found)) + 1
				if offset == last + 1 { offset = buffer[..<last].lastIndex(of: 0x0A).map { $0 + 1 } ?? 0 }
				return (newlines(in: UnsafeRawBufferPointer(rebasing: buffer[..<offset])), offset)
			}
		}

		private static func newlines(in buffer: UnsafeRawBufferPointer) -> Int {
			guard let base = buffer.baseAddress else { return 0 }
			var count = 0
			var offset = 0
			while let found = memchr(base.advanced(by: offset), 0x0A, buffer.count - offset) {
				offset = base.distance(to: UnsafeRawPointer(found)) + 1
				count += 1
			}
			return count
		}
	}
#endif
