import Foundation
import QuadModels
import Testing
@testable import QuadLink

/// The follower's copies of followed transcripts.
struct TranscriptMirrorTests {
	let directory = FileManager.default.temporaryDirectory.appending(path: "TranscriptMirrorTests-\(UUID().uuidString)")
	let key = TranscriptFollowKey(nodeID: "owner", sessionID: "s1")

	private func chunk(_ range: Range<Int>, firstLine: Int = 0) -> TranscriptChunk {
		TranscriptChunk(ownerNodeID: "owner", sessionID: "s1", startLine: range.lowerBound, firstLine: firstLine, lines: range.map { Data(#"{"n":\#($0)}"#.utf8) })
	}

	private func held(_ mirror: TranscriptMirror) -> [String] {
		mirror.lines(of: key, from: 0).lines.map { String(decoding: $0, as: UTF8.self) }
	}

	@Test func appendsInOrderAndSkipsWhatItHolds() throws {
		defer { try? FileManager.default.removeItem(at: directory) }
		let mirror = TranscriptMirror(directory: directory)
		#expect(mirror.state(of: key) == nil)
		guard case .appended(let first) = mirror.append(chunk(0..<3), to: key) else { Issue.record("not appended"); return }
		#expect(first.firstLine == 0 && first.nextLine == 3)
		guard case .appended(let second) = mirror.append(chunk(2..<6), to: key) else { Issue.record("overlap not appended"); return }
		#expect(second.nextLine == 6)
		guard case .unchanged(let third) = mirror.append(chunk(1..<4), to: key) else { Issue.record("duplicate not skipped"); return }
		#expect(third.nextLine == 6)
		#expect(held(mirror) == (0..<6).map { #"{"n":\#($0)}"# })
		// Reading on from an offset returns only what came after it.
		let start = mirror.lines(of: key, from: 0).end
		_ = mirror.append(chunk(6..<7), to: key)
		#expect(mirror.lines(of: key, from: start).lines == [Data(#"{"n":6}"#.utf8)])
	}

	@Test func gapsAreDropped() throws {
		defer { try? FileManager.default.removeItem(at: directory) }
		let mirror = TranscriptMirror(directory: directory)
		// An empty mirror takes only a chunk that starts at the follow's first line.
		#expect(mirror.append(chunk(5..<8, firstLine: 2), to: key) == .gap(nil))
		guard case .appended = mirror.append(chunk(2..<4, firstLine: 2), to: key) else { Issue.record("not appended"); return }
		guard case .gap(let state) = mirror.append(chunk(6..<8, firstLine: 2), to: key) else { Issue.record("gap accepted"); return }
		#expect(state?.nextLine == 4 && state?.firstLine == 2)
		#expect(held(mirror).count == 2)
		// An empty chunk records where the follow starts.
		let other = TranscriptFollowKey(nodeID: "owner", sessionID: "s2")
		guard case .unchanged(let empty) = mirror.append(TranscriptChunk(ownerNodeID: "owner", sessionID: "s2", startLine: 9, firstLine: 9, lines: []), to: other) else { Issue.record("empty chunk"); return }
		#expect(empty.firstLine == 9 && empty.nextLine == 9)
	}

	@Test func bookkeepingSurvivesReopeningAndACutShortWrite() throws {
		defer { try? FileManager.default.removeItem(at: directory) }
		let written = Date(timeIntervalSince1970: 1_800_000_000)
		_ = TranscriptMirror(directory: directory).append(chunk(3..<6, firstLine: 3), to: key, now: written)
		let reopened = TranscriptMirror(directory: directory)
		#expect(reopened.state(of: key) == TranscriptMirror.State(firstLine: 3, nextLine: 6, byteCount: 24, updatedAt: written))
		// A partial line left by an interrupted write is cut off and the lines counted again.
		let handle = try FileHandle(forWritingTo: reopened.linesURL(key))
		try handle.seekToEnd()
		try handle.write(contentsOf: Data(#"{"n":6"#.utf8))
		try handle.close()
		#expect(reopened.state(of: key)?.nextLine == 6)
		#expect(try Data(contentsOf: reopened.linesURL(key)).count == 24)
		guard case .appended(let state) = reopened.append(chunk(6..<7, firstLine: 3), to: key) else { Issue.record("not appended"); return }
		#expect(state.nextLine == 7)
		#expect(held(reopened).count == 4)
	}

	@Test func pruneDeletesMirrorsUntouchedFor30Days() throws {
		defer { try? FileManager.default.removeItem(at: directory) }
		let mirror = TranscriptMirror(directory: directory)
		let old = TranscriptFollowKey(nodeID: "gone", sessionID: "old")
		_ = mirror.append(TranscriptChunk(ownerNodeID: "gone", sessionID: "old", startLine: 0, firstLine: 0, lines: [Data("{}".utf8)]), to: old)
		_ = mirror.append(chunk(0..<1), to: key)
		let longAgo = Date.now.addingTimeInterval(-31 * 86_400)
		for url in [mirror.linesURL(old), mirror.stateURL(old)] {
			try FileManager.default.setAttributes([.modificationDate: longAgo], ofItemAtPath: url.path)
		}
		mirror.prune()
		#expect(mirror.state(of: old) == nil)
		#expect(!FileManager.default.fileExists(atPath: mirror.folder(old).path))
		#expect(mirror.state(of: key)?.nextLine == 1)
	}
}
