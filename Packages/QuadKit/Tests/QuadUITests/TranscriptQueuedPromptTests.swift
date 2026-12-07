import Foundation
import Testing
import QuadModels
@testable import QuadUI

/// Prompts sent while a turn runs (`queued_command` attachments) show as user bubbles inside that turn.
struct TranscriptQueuedPromptTests {
	static func fold() async throws -> TranscriptFold {
		await TranscriptFold.build(sessionId: "s", entries: try Fixtures.transcript("transcript-queued-prompt-synthesized"))
	}

	static func describe(_ row: TranscriptRow) -> String {
		switch row.kind {
		case .user(let text): "user \(text)"
		case .queuedPrompt(let text): "queued \(text)"
		case .assistant(let text, _): "assistant \(text)"
		case .tool(let call): "tool \(call.name)"
		case .turnEnd(let summary): "footer \(summary.footnote)"
		default: "other"
		}
	}

	@Test func humanQueuedPromptsShowAtTheirChainedPositionAndOthersStayHidden() async throws {
		let rows = try await Self.fold().items.map(Self.describe)
		#expect(rows == ["user Fix the footer links", "tool Bash", "queued please build it first", "queued and run the tests", "assistant Built, tested, fixed.", "footer ↑15 in · ↓27 out", "user Thanks, commit it", "assistant Committed.", "footer ↑3 in · ↓2 out"])
	}

	@Test func systemReminderBlocksOfAPromptAreHidden() async throws {
		let prompt = try #require(try await Self.fold().items.first { Self.describe($0) == "user Thanks, commit it" })
		#expect(prompt.id.hasSuffix("#1"), "block 0 is the reminder")
	}

	@Test func queuedPromptsBelongToTheTurnTheyWereAbsorbedInto() async throws {
		let rows = try await Self.fold().items
		let outline = TurnOutline.outline(rows)
		#expect(outline.map(\.prompt) == ["Fix the footer links", "Thanks, commit it"])
		#expect(outline[0].turn.rows.filter { if case .queuedPrompt = $0.kind { true } else { false } }.count == 2)
		#expect(outline[0].result == "Built, tested, fixed.")
	}

	@Test func listModesShowQueuedPrompts() async throws {
		let rows = try await Self.fold().items
		for mode in [TranscriptMode.full, .compact, .messages] {
			let texts = TranscriptDisplayItem.items(rows, mode: mode).compactMap { if case .row(let row) = $0 { Self.describe(row) } else { nil } }
			#expect(texts.filter { $0.hasPrefix("queued") } == ["queued please build it first", "queued and run the tests"], "\(mode)")
		}
	}

	@Test func aStillQueuedPromptShowsLastExceptInAHostedSessionsHistory() async throws {
		let line = #"{"type":"queue-operation","operation":"enqueue","timestamp":"2026-11-30T11:00:11.000Z","sessionId":"s","content":"and push"}"#
		let entries = try Fixtures.transcript("transcript-queued-prompt-synthesized") + [JSONLines.decode(TranscriptEntry.self, from: line)]
		let shown = await TranscriptFold.build(sessionId: "s", entries: entries).items.map(Self.describe)
		#expect(shown.suffix(2) == ["queued and push", "footer ↑3 in · ↓2 out"])
		let hosted = await TranscriptFold.build(sessionId: "s", entries: entries, includesQueuedPrompts: false).items.map(Self.describe)
		#expect(!hosted.contains("queued and push"))
	}

	@Test func aPromptSentWhileATurnRunsIsQueued() {
		var fold = TranscriptFold()
		fold.appendUserText("Start")
		fold.appendUserText("Also this")
		#expect(fold.items.map(Self.describe) == ["user Start", "queued Also this"])
		#expect(TurnOutline.outline(fold.items).count == 1)
	}
}
