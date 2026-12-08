import Foundation
import Testing
import QuadModels
@testable import QuadUI

/// A desktop-app turn ends with a `wrap_up` call and then the reply. The box (recap, question, choices) is what the
/// user has to answer, so it must show in every list mode as its own card, under the reply as in the desktop app,
/// and never folded into a tool group.
struct WrapUpPlacementTests {
	static let wrapUpInput: JSONValue = ["recap": "Deleted the worktree.", "ask": "Delete the build folders too?", "actions": [["label": "Delete them"], ["label": "Keep them"]]]

	static func rows() -> [TranscriptRow] {
		[
			TranscriptRow(id: "p1", kind: .user("Clean up")),
			TranscriptRow(id: "b1", kind: .tool(ToolCall(id: "b1", name: "Bash", input: ["command": "rm -rf x"]))),
			TranscriptRow(id: "w1", kind: .tool(ToolCall(id: "w1", name: "mcp__ccd_turn__wrap_up", input: wrapUpInput))),
			TranscriptRow(id: "a1", kind: .assistant("All deleted.", isStreaming: false)),
			TranscriptRow(id: "end1", kind: .turnEnd(TurnSummary(isError: false))),
			TranscriptRow(id: "p2", kind: .user("Delete them")),
			TranscriptRow(id: "a2", kind: .assistant("Done.", isStreaming: false)),
		]
	}

	static func ids(_ items: [TranscriptDisplayItem]) -> [String] {
		items.map { item in
			switch item {
			case .tools(let group): "tools[" + group.calls.map(\.id).joined(separator: ",") + "]"
			default: item.id
			}
		}
	}

	@Test func fullShowsTheBoxUnderTheReply() {
		#expect(Self.ids(TranscriptDisplayItem.items(Self.rows(), mode: .full)) == ["p1", "b1", "a1", "w1", "end1", "p2", "a2"])
	}

	@Test func compactKeepsTheBoxOutOfTheToolGroup() {
		let items = TranscriptDisplayItem.items(Self.rows(), mode: .compact)
		#expect(Self.ids(items) == ["p1", "tools[b1]", "a1", "w1", "p2", "a2"])
		#expect(items.contains { if case .reply(let row) = $0 { row.id == "a1" } else { false } }, "the reply keeps its footer")
	}

	@Test func messagesShowsTheBox() {
		#expect(Self.ids(TranscriptDisplayItem.items(Self.rows(), mode: .messages)) == ["p1", "a1", "w1", "p2", "a2"])
	}

	@Test func aBoxWithNoReplyAfterItStaysPut() {
		let rows = Array(Self.rows().prefix(3))
		#expect(WrapUpPlacement.afterReplies(rows).map(\.id) == ["p1", "b1", "w1"])
	}

	/// Only a question still open can be answered: clicking an old box's choice would send a stale answer as a new prompt.
	@Test func onlyTheNewestUnansweredBoxIsAnswerable() {
		let items = { (rows: [TranscriptRow]) in TranscriptDisplayItem.items(rows, mode: .full) }
		#expect(WrapUpPlacement.answerableID(items(Array(Self.rows().prefix(5)))) == "w1")
		#expect(WrapUpPlacement.answerableID(items(Self.rows())) == nil, "the user answered with a prompt")
		let queued = Array(Self.rows().prefix(5)) + [TranscriptRow(id: "q", kind: .queuedPrompt("Keep them"))]
		#expect(WrapUpPlacement.answerableID(items(queued)) == nil)
		let closed = Array(Self.rows().prefix(5)) + [TranscriptRow(id: "w2", kind: .tool(ToolCall(id: "w2", name: "mcp__ccd_turn__wrap_up", input: ["recap": "Nothing left."])))]
		#expect(WrapUpPlacement.answerableID(items(closed)) == nil, "a later box without a question closes it")
	}

	@Test func aSubagentsWrapUpIsAnOrdinaryTool() {
		let row = TranscriptRow(id: "w", kind: .tool(ToolCall(id: "w", name: "mcp__ccd_turn__wrap_up", input: Self.wrapUpInput)), isSidechain: true)
		#expect(row.wrapUp == nil)
	}
}
