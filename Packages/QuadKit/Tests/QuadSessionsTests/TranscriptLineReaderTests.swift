import Foundation
import Testing
@testable import QuadSessions

/// The owner's side of following: numbered raw lines of a transcript (docs/protocol.md §6).
struct TranscriptLineReaderTests {
	/// `count` lines `{"n":<index>}` padded to `width` bytes each (newline included).
	private func lines(_ range: Range<Int>, width: Int = 20) -> String {
		range.map { index in
			let line = #"{"n":\#(index)}"#
			return line + String(repeating: " ", count: max(0, width - 1 - line.utf8.count)) + "\n"
		}.joined()
	}

	private func numbers(_ lines: [Data]) -> [Int] {
		lines.compactMap { (try? JSONSerialization.jsonObject(with: $0) as? [String: Int])?["n"] }
	}

	@Test func startsAtTheCursor() throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		let url = try fake.writeTranscript("s", lines: [])
		try Data(lines(0..<10).utf8).write(to: url)
		var reader = try TranscriptLineReader(url: url, cursor: 4, backfillBytes: 1 << 20)
		#expect(reader.firstLine == 4)
		#expect(numbers(try reader.read()) == Array(4..<10))
		#expect(reader.nextLine == 10)
		// A cursor past the end starts at the last complete line.
		let past = try TranscriptLineReader(url: url, cursor: 50, backfillBytes: 1 << 20)
		#expect(past.firstLine == 10)
	}

	@Test func noCursorBackfillsOnlyTheRecentTail() throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		let url = try fake.writeTranscript("s", lines: [])
		try Data(lines(0..<100).utf8).write(to: url)
		var reader = try TranscriptLineReader(url: url, cursor: nil, backfillBytes: 205)
		#expect(reader.firstLine == 90)
		let backfill = try reader.read()
		#expect(numbers(backfill) == Array(90..<100))
		#expect(backfill.reduce(0) { $0 + $1.count + 1 } <= 205)
		// A small file is sent whole.
		var whole = try TranscriptLineReader(url: url, cursor: nil, backfillBytes: 1 << 20)
		#expect(whole.firstLine == 0)
		#expect(try whole.read().count == 100)
		// One last line longer than the limit is still sent.
		let single = try TranscriptLineReader(url: url, cursor: nil, backfillBytes: 5)
		#expect(single.firstLine == 99)
	}

	@Test func holdsBackAPartialLineAndPicksUpAppends() throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		let url = try fake.writeTranscript("s", lines: [])
		try Data(lines(0..<3).utf8).write(to: url)
		try append(#"{"n":3"#, to: url)
		var reader = try TranscriptLineReader(url: url, cursor: 0, backfillBytes: 1 << 20)
		#expect(numbers(try reader.read()) == [0, 1, 2])
		#expect(try reader.read().isEmpty)
		try append("}\n" + lines(4..<6), to: url)
		let more = try reader.read()
		#expect(numbers(more) == [3, 4, 5])
		#expect(reader.nextLine == 6)
		// Empty lines count too.
		try append("\n" + lines(7..<8), to: url)
		#expect(try reader.read().count == 2)
		#expect(reader.nextLine == 8)
	}

	@Test func readsAtMostTheGivenBytesPerCall() throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		let url = try fake.writeTranscript("s", lines: [])
		try Data(lines(0..<10).utf8).write(to: url)
		var reader = try TranscriptLineReader(url: url, cursor: 0, backfillBytes: 1 << 20)
		#expect(numbers(try reader.read(maxBytes: 50)) == [0, 1])
		#expect(numbers(try reader.read(maxBytes: 1 << 20)) == Array(2..<10))
	}
}
