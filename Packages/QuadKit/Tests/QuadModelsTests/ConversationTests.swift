import Foundation
import Testing
@testable import QuadModels

struct ConversationTests {
	@Test func buildsConversationFromTranscript() throws {
		let conversation = Conversation(sessionId: "s", entries: try Fixtures.transcript("transcript-sample"))
		#expect(conversation.title == "Rename foo")
		#expect(conversation.cwd == "/Users/me/Projects/Demo")
		let kinds = conversation.items.map(\.kind)
		#expect(kinds.first == .userText("Rename foo to bar in Demo.swift"))
		#expect(kinds.contains(.thinking("")))
		#expect(kinds.contains(.assistantText("Renamed foo to bar and the build passes.")))
		#expect(!kinds.contains { if case .userText(let text) = $0 { text.hasPrefix("<local-command") } else { false } })
		#expect(kinds.contains(.systemNotice("Conversation compacted")))
		#expect(kinds.contains(.compactSummary("This session is being continued from a previous conversation...")))
		#expect(!kinds.contains(.userText("This session is being continued from a previous conversation...")))
		#expect(Set(conversation.items.map(\.id)).count == conversation.items.count)
	}

	@Test func extractsToolPayloads() throws {
		let items = Conversation(sessionId: "s", entries: try Fixtures.transcript("transcript-sample")).items
		let uses = items.compactMap { if case .toolUse(let use) = $0.kind { use } else { nil } }
		guard case .edit(let edit) = uses.first?.payload else { Issue.record("expected edit"); return }
		#expect(edit.filePath == "/Users/me/Projects/Demo/Demo.swift")
		guard case .bash(let bash) = uses.last?.payload else { Issue.record("expected bash"); return }
		#expect(bash == BashCommand(command: "swift build", description: "Build the package", timeoutMs: 120000))
		let results = items.compactMap { if case .toolResult(let result) = $0.kind { result } else { nil } }
		#expect(results.first?.structured?["filePath"]?.stringValue == edit.filePath)
	}

	@Test func parsesMultiEdit() {
		let input = JSONValue.object(["file_path": .string("/a.swift"), "edits": .array([.object(["old_string": .string("a"), "new_string": .string("b")])])])
		#expect(ToolPayload(toolName: "MultiEdit", input: input) == .multiEdit(filePath: "/a.swift", edits: [FileEdit(filePath: "/a.swift", oldString: "a", newString: "b")]))
		#expect(ToolPayload(toolName: "Read", input: input) == .other)
	}

	@Test func diffsLines() {
		let diff = TextDiff(old: "let foo = 1\nkeep\nprint(foo)", new: "let bar = 1\nkeep\nprint(bar)\nextra")
		#expect(diff.removedCount == 2)
		#expect(diff.addedCount == 3)
		#expect(diff.lines.filter { $0.kind == .unchanged }.map(\.text) == ["keep"])
		#expect(diff.lines.first == TextDiff.Line(kind: .removed, text: "let foo = 1"))
	}

	@Test func identicalTextHasNoChanges() {
		let diff = TextDiff(old: "a\nb", new: "a\nb")
		#expect(diff.addedCount == 0 && diff.removedCount == 0 && diff.lines.count == 2)
	}

	@Test func diffOfNewFileIsOnlyAdditions() {
		let diff = TextDiff(old: "", new: "hi")
		#expect(diff.lines == [TextDiff.Line(kind: .added, text: "hi")])
		#expect(TextDiff(old: "gone", new: "").lines == [TextDiff.Line(kind: .removed, text: "gone")])
		#expect(TextDiff(old: "", new: "hi\n").lines == [TextDiff.Line(kind: .added, text: "hi")])
	}
}

struct TurnUsageTests {
	/// Turn 1: response A (two entries sharing `msg_A`, counted once with its last usage) plus response B.
	@Test func groupsUsagePerTurnCountingEachResponseOnce() throws {
		let entries = try Fixtures.transcript("transcript-turn-usage")
		let turns = Conversation.turnUsages(entries)
		#expect(turns.count == 2)
		#expect(turns.map(\.promptUUID) == ["t0000000-0000-4000-8000-000000000001", "t0000000-0000-4000-8000-000000000006"] as [String?])
		let first: [Int] = [turns[0].inputTokens, turns[0].outputTokens, turns[0].cacheReadTokens, turns[0].cacheWriteTokens]
		let second: [Int] = [turns[1].inputTokens, turns[1].outputTokens, turns[1].cacheReadTokens, turns[1].cacheWriteTokens]
		#expect(first == [13, 47, 2200, 250])
		#expect(second == [2, 4, 1300, 0])
	}
}
