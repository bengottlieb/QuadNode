import Foundation
import Testing
import QuadModels
@testable import QuadUI

/// Tag-wrapped user content that isn't a typed prompt shows as event rows that don't start a turn.
struct TranscriptUserEventTests {
	static func rows() async throws -> [TranscriptRow] {
		await TranscriptFold.build(sessionId: "s", entries: try Fixtures.transcript("transcript-user-events-synthesized")).items
	}

	static func describe(_ row: TranscriptRow) -> String {
		switch row.kind {
		case .user(let text): "user \(text)"
		case .userImage(let image): "image \(image.count) \(image.images.first ?? nil == nil ? "placeholder" : "inline")"
		case .event(let event): "event \(event.title)" + (event.detail.isEmpty ? "" : " | \(event.detail)")
		case .assistant(let text, _): "assistant \(text)"
		case .turnEnd(let summary): "footer \(summary.footnote)"
		default: "other"
		}
	}

	@Test func taggedEntriesBecomeEventRows() async throws {
		let rows = try await Self.rows().map(Self.describe)
		#expect(rows == [
			"user Start", "assistant Ok.",
			"event /model haiku | Set model to haiku",
			"event ! ls | a b",
			"event Background task finished: Agent \"Review\" finished | All good.",
			"assistant Noted.",
			"event Note from linked sessions | The session \"Y\" you started finished.\n\nY finished",
			"event Note from linked sessions | Linked session update.",
			"event Message from “Other” | hello there",
			"event Create Pr Command | <create-pr-command>\nOpen a PR.\n</create-pr-command>",
			"footer ↑4 in · ↓6 out",
			"user Real prompt", "assistant Done.", "footer ↑5 in · ↓6 out",
			"image 1 inline", "assistant Nice picture.", "footer ↑7 in · ↓8 out",
			"user pasted text", "assistant Seen.", "footer ↑9 in · ↓10 out",
		])
	}

	@Test func eventsStayInTheTurnTheyFollow() async throws {
		let outline = TurnOutline.outline(try await Self.rows())
		#expect(outline.map(\.prompt) == ["Start", "Real prompt", "Image", "pasted text"])
		#expect(outline[0].result == "Noted.")
	}

	@Test func messagesOnlyKeepsTheUsersOwnCommands() async throws {
		let rows = TranscriptDisplayItem.items(try await Self.rows(), mode: .messages).compactMap { if case .row(let row) = $0 { Self.describe(row) } else { nil } }
		#expect(rows.filter { $0.hasPrefix("event") } == ["event /model haiku | Set model to haiku", "event ! ls | a b"])
	}

	@Test func compactShowsEveryEventAsARow() async throws {
		let rows = TranscriptDisplayItem.items(try await Self.rows(), mode: .compact).compactMap { if case .row(let row) = $0 { Self.describe(row) } else { nil } }
		#expect(rows.filter { $0.hasPrefix("event") }.count == 7)
	}

	@Test(arguments: [
		("<bash-stdout>out</bash-stdout><bash-stderr>err</bash-stderr>", "Shell output", "out\nerr"),
		("<command-message>init</command-message>\n<command-name>/init</command-name>", "/init", ""),
		("<task-notification><status>failed</status></task-notification>", "Background task failed", ""),
		("<some-thing a=\"1\">raw</some-thing>", "Some Thing", "<some-thing a=\"1\">raw</some-thing>"),
	])
	func tagsParseTolerantly(text: String, title: String, detail: String) {
		guard case .event(let event) = UserText.parse(text) else { Issue.record("not an event: \(text)"); return }
		#expect(event.title == title)
		#expect(event.detail == detail)
	}

	@Test func remindersAndPlainTextParse() {
		#expect(UserText.parse("<system-reminder>x</system-reminder>") == .hidden)
		#expect(UserText.parse("<system-reminder>x</system-reminder>\n\nhi") == .prompt("hi"))
		#expect(UserText.parse("a < b") == .prompt("a < b"))
		#expect(UserText.parse("<b>bold</b> text") == .prompt("<b>bold</b> text"), "typed HTML stays a prompt")
		#expect(UserText.parse("<div> isn't rendering") == .prompt("<div> isn't rendering"))
	}
}
