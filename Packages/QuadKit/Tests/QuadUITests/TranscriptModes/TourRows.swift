import Foundation
import QuadModels
@testable import QuadUI

/// The demo tour (a synthesized three-turn transcript) folded as a stored session shows it.
enum TourRows {
	static let start = Date(timeIntervalSinceReferenceDate: 820_000_000)

	static func fold() async -> TranscriptFold {
		await TranscriptFold.build(sessionId: DemoTour.sessionId, entries: DemoTour.entries(start: start))
	}

	static func rows() async -> [TranscriptRow] { await fold().items }

	static func tool(_ id: String, _ name: String, _ input: JSONValue, at seconds: Double, finished: Double?, isError: Bool = false, sidechain: Bool = false) -> TranscriptRow {
		let result = finished.map { _ in ToolResult(toolUseId: id, isError: isError, text: "") }
		let call = ToolCall(id: id, name: name, input: input, result: result, finishedAt: finished.map { start.addingTimeInterval($0) })
		return TranscriptRow(id: id, kind: .tool(call), isSidechain: sidechain, date: start.addingTimeInterval(seconds))
	}

	static func prompt(_ id: String, _ text: String, at seconds: Double) -> TranscriptRow {
		TranscriptRow(id: id, kind: .user(text), date: start.addingTimeInterval(seconds))
	}
}
