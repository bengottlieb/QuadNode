import Foundation
import Testing
import QuadModels
@testable import QuadUI

struct TranscriptModeFilterTests {
	@Test func fullKeepsEveryRow() async {
		let rows = await TourRows.rows()
		#expect(TranscriptDisplayItem.items(rows, mode: .full).map(\.id) == rows.map(\.id))
	}

	@Test func compactGroupsEachRunOfToolCalls() async throws {
		let items = TranscriptDisplayItem.items(await TourRows.rows(), mode: .compact)
		let groups = items.compactMap { if case .tools(let group) = $0 { group } else { nil } }
		#expect(groups.map(\.calls.count) == [3, 6, 4])
		#expect(groups.map(\.title) == ["Searched for href=\"about, read 2 files", "Edited 3 files, ran 2 commands", "Ran 2 subagents, edited Header.tsx, ran npm run build"])
		#expect(groups.map(\.failedCount) == [0, 1, 0])
		#expect(groups[1].lineCounts.added == 13)
		let rows = items.compactMap { if case .row(let row) = $0 { row } else { nil } }
		#expect(rows.allSatisfy { row in
			switch row.kind {
			case .tool, .thinking, .turnEnd: false
			default: !row.isSidechain
			}
		})
		#expect(rows.count == 3, "three prompts")
		let replies = items.compactMap { if case .reply(let row) = $0 { row } else { nil } }
		#expect(replies.count == 3, "each turn's last text is a reply with a footer")
	}

	@Test func theRunningTurnsTextIsNotAReplyYet() async {
		let rows = await TourRows.rows()
		let replies = { (isRunning: Bool) in
			TranscriptDisplayItem.items(rows, mode: .compact, isRunning: isRunning).filter { if case .reply = $0 { true } else { false } }.count
		}
		#expect(replies(false) == 3)
		#expect(replies(true) == 2)
	}

	@Test func messagesKeepPromptsAndEachTurnsLastReply() {
		let rows = [
			TourRows.prompt("p1", "Do it", at: 0),
			TranscriptRow(id: "a1", kind: .assistant("Let me look.", isStreaming: false)),
			TranscriptRow(id: "th", kind: .thinking("", isStreaming: false)),
			TourRows.tool("t1", "Read", ["file_path": "/a.swift"], at: 1, finished: 2),
			TranscriptRow(id: "side", kind: .assistant("Subagent text", isStreaming: false), isSidechain: true),
			TranscriptRow(id: "a2", kind: .assistant("Done.", isStreaming: false)),
			TranscriptRow(id: "n", kind: .notice("Conversation compacted")),
			TranscriptRow(id: "end", kind: .turnEnd(TurnSummary(isError: false, outputTokens: 4))),
			TourRows.prompt("p2", "Again", at: 9),
			TranscriptRow(id: "fail", kind: .turnEnd(TurnSummary(isError: true, message: "Overloaded"))),
		]
		#expect(TranscriptDisplayItem.messages(rows).map(\.id) == ["p1", "a2", "p2", "fail"])
	}

	@Test func singleCallPhrases() {
		func call(_ name: String, _ input: JSONValue, structured: JSONValue? = nil) -> ToolCall {
			ToolCall(id: name, name: name, input: input, result: ToolResult(toolUseId: name, isError: false, text: "", structured: structured))
		}
		#expect(ToolPhrase.phrase(call("Edit", ["file_path": "/p/Foo.swift"])) == "Edited Foo.swift")
		#expect(ToolPhrase.phrase(call("Write", ["file_path": "/p/New.swift"], structured: ["type": "create"])) == "Created New.swift")
		#expect(ToolPhrase.phrase(call("Write", ["file_path": "/p/Old.swift"])) == "Wrote Old.swift")
		#expect(ToolPhrase.phrase(call("Bash", ["command": "swift test\n--parallel"])) == "Ran swift test")
		#expect(ToolPhrase.phrase(call("WebFetch", ["url": "https://example.com/a"])) == "Fetched example.com")
		#expect(ToolPhrase.phrase(call("mcp__x__y", .null)) == "Used mcp__x__y")
		let reads = ["/a", "/b", "/a"].map { call("Read", ["file_path": .string($0)]) }
		#expect(ToolGroup(id: "g", calls: reads).title == "Read 2 files")
		let mixed = [call("Read", ["file_path": "/a"]), call("Bash", ["command": "ls"]), call("Grep", ["pattern": "x"]), call("WebSearch", ["query": "q"])]
		#expect(ToolGroup(id: "g", calls: mixed).title == "Read a, ran ls, searched for x and 1 more action")
		#expect(ToolGroup(id: "g", calls: mixed + mixed.suffix(1)).summary.moreCount == 2)
	}

	/// A call without a result hasn't finished: its phrase is in the present tense, and so is its kind's in a group.
	@Test func unfinishedCallPhrases() {
		func open(_ name: String, _ input: JSONValue) -> ToolCall { ToolCall(id: UUID().uuidString, name: name, input: input) }
		func done(_ name: String, _ input: JSONValue) -> ToolCall {
			ToolCall(id: UUID().uuidString, name: name, input: input, result: ToolResult(toolUseId: name, isError: false, text: ""))
		}
		#expect(ToolPhrase.phrase(open("Read", ["file_path": "/p/Foo.swift"])) == "Reading Foo.swift")
		#expect(ToolPhrase.phrase(open("MultiEdit", ["file_path": "/p/Foo.swift"])) == "Editing Foo.swift")
		#expect(ToolPhrase.phrase(open("Write", ["file_path": "/p/Foo.swift"])) == "Writing Foo.swift")
		#expect(ToolPhrase.phrase(open("Bash", ["command": "touch denied.txt"])) == "Running touch denied.txt")
		#expect(ToolPhrase.phrase(open("Grep", ["pattern": "x"])) == "Searching for x")
		#expect(ToolPhrase.phrase(open("WebSearch", ["query": "q"])) == "Searching the web for q")
		#expect(ToolPhrase.phrase(open("WebFetch", ["url": "https://example.com/a"])) == "Fetching example.com")
		#expect(ToolPhrase.phrase(open("TodoWrite", .null)) == "Updating the to-do list")
		#expect(ToolPhrase.phrase(open("mcp__x__y", .null)) == "Using mcp__x__y")
		#expect(ToolPhrase.phrase(open("Agent", ["description": "Look around"])).hasPrefix("Running subagent: "))

		let commands = [done("Bash", ["command": "ls"]), open("Bash", ["command": "pwd"])]
		#expect(ToolPhrase.phrase(.command, calls: commands) == "Running 2 commands")
		#expect(ToolPhrase.phrase(.command, calls: commands.prefix(1).map { $0 } + [done("Bash", ["command": "pwd"])]) == "Ran 2 commands")
		#expect(ToolPhrase.phrase(.read, calls: [done("Read", ["file_path": "/a"]), open("Read", ["file_path": "/b"]), done("Read", ["file_path": "/c"])]) == "Reading 3 files")
		#expect(ToolPhrase.phrase(.edit, calls: [open("Edit", ["file_path": "/a"]), open("Edit", ["file_path": "/b"])]) == "Editing 2 files")
		#expect(ToolPhrase.phrase(.search, calls: [open("Grep", ["pattern": "a"]), open("Glob", ["pattern": "b"])]) == "Running 2 searches")
		#expect(ToolPhrase.phrase(.web, calls: [open("WebFetch", .null), done("WebSearch", .null)]) == "Fetching 2 pages")
		#expect(ToolPhrase.phrase(.subagent, calls: [open("Agent", .null), open("Task", .null)]) == "Running 2 subagents")
		#expect(ToolPhrase.phrase(.other, calls: [open("a", .null), done("b", .null)]) == "Using 2 tools")
		// Later phrases in a group's title start lower-case, finished or not.
		#expect(ToolGroup(id: "g", calls: [done("Read", ["file_path": "/a"]), open("Bash", ["command": "touch denied.txt"])]).title == "Read a, running touch denied.txt")
	}
}
