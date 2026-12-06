import Foundation
import Nearby
import QuadModels

extension TranscriptChunk {
	/// The longest line sent as it is (256 KiB); a longer one is shrunk first (`TranscriptLine.fitted`). A chunk holding
	/// one such line, even incompressible, is base64-encoded three times on its way into a frame (chunk JSON, message
	/// JSON, Nearby's envelope: about 2.45× with escaped slashes), about 640 KB, well inside `wireByteBudget`.
	static let lineByteBudget = 256 << 10
	/// Raw bytes gathered into one chunk before it's compressed and checked (1 MiB): typical JSONL compresses 5–10×, so
	/// most chunks fit at once; one that doesn't is split in half until it does.
	static let rawByteBudget = 1 << 20

	/// `lines` (shrunk to `lineByteBudget`) starting at `startLine`, as chunks that each pass `fits`; one empty chunk
	/// when there are no lines (it tells the follower where the follow starts and that it's current).
	static func chunks(owner: String, session: String, startLine: Int, firstLine: Int, lines: [Data], fits: (TranscriptChunk) -> Bool) -> [TranscriptChunk] {
		let fitted = lines.map { TranscriptLine.fitted($0, budget: lineByteBudget) }
		guard !fitted.isEmpty else { return [TranscriptChunk(ownerNodeID: owner, sessionID: session, startLine: startLine, firstLine: firstLine, lines: [])] }
		var chunks: [TranscriptChunk] = []
		func emit(_ range: Range<Int>) {
			let chunk = TranscriptChunk(ownerNodeID: owner, sessionID: session, startLine: startLine + range.lowerBound, firstLine: firstLine, lines: Array(fitted[range]))
			if range.count == 1 || fits(chunk) { chunks.append(chunk); return }
			let middle = range.lowerBound + range.count / 2
			emit(range.lowerBound..<middle)
			emit(middle..<range.upperBound)
		}
		var start = 0
		var bytes = 0
		for (index, line) in fitted.enumerated() {
			if index > start, bytes + line.count > rawByteBudget {
				emit(start..<index)
				start = index
				bytes = 0
			}
			bytes += line.count + 1
		}
		emit(start..<fitted.count)
		return chunks
	}

	/// `chunks(…)` whose `TranscriptChunkMessage`s each fit in one Nearby frame.
	static func forNearby(owner: String, session: String, startLine: Int, firstLine: Int, lines: [Data]) -> [TranscriptChunk] {
		chunks(owner: owner, session: session, startLine: startLine, firstLine: firstLine, lines: lines) { chunk in
			guard let data = try? chunk.encoded(), let wire = try? Data(nearbyMessage: TranscriptChunkMessage(chunk: data)) else { return false }
			return wire.count <= NodeSnapshotMessage.wireByteBudget
		}
	}
}
