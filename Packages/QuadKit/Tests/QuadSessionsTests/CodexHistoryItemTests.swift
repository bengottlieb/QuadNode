import Foundation
import QuadModels
@testable import QuadSessions
import Testing

struct CodexHistoryItemTests {
	let start = Date(timeIntervalSince1970: 100)
	let finish = Date(timeIntervalSince1970: 105)

	func decode(_ json: String) throws -> [TranscriptItem] {
		CodexHistoryItem.decode(try JSONLines.decode(JSONValue.self, from: json), turnID: "turn", date: start, completedAt: finish)
	}

	@Test func messagesAndNotices() throws {
		let user = try decode(#"{"type":"userMessage","id":"m","content":[{"type":"text","text":"Look here"},{"type":"image","url":"data:image/png;base64,abc"}]}"#)
		#expect(user.map(\.kind) == [.userText("Look here\n[Image]")])
		#expect(user.first?.date == start)
		#expect(try decode(#"{"type":"agentMessage","id":"a","text":"Done."}"#).map(\.kind) == [.assistantText("Done.")])
		#expect(try decode(#"{"type":"reasoning","id":"r","summary":["First","Next"],"content":["private"]}"#).map(\.kind) == [.thinking("First\nNext")])
		#expect(try decode(#"{"type":"subAgentActivity","id":"s","agentPath":"/review","kind":"completed"}"#).map(\.kind) == [.systemNotice("Subagent /review completed")])
		#expect(try decode(#"{"type":"hookPrompt","id":"h"}"#).isEmpty)
		#expect(try decode(#"{"type":"futureItem","id":"x","text":"hidden"}"#).isEmpty)
	}

	@Test func agentDisplayPolicyAppliesBeforeReadingOriginalText() throws {
		func kinds(_ moderation: String) throws -> [TranscriptItem.Kind] {
			try decode(#"{"type":"agentMessage","id":"a","text":"original","moderation":"# + moderation + "}").map(\.kind)
		}
		#expect(try kinds("null") == [.assistantText("original")])
		#expect(try kinds(#"{"moderated":false,"display":null}"#) == [.assistantText("original")])
		#expect(try kinds(#"{"moderated":true,"display":{"version":1,"mode":"show","trustedContacts":"skip"}}"#) == [.assistantText("original")])
		#expect(try kinds(#"{"moderated":false,"display":{"version":1,"mode":"hide","replacement":{"kind":"wellbeingPromptHelpline"}}}"#) == [.systemNotice("Open this session in the desktop app to view the support message.")])
		for display in [#"{"version":1,"mode":"block","reason":{"kind":"cyber"}}"#, #"{"version":1,"mode":"block","reason":{"kind":"protection","protectionType":"example"}}"#, #"{"version":1,"mode":"future"}"#, #"{"version":2,"mode":"show"}"#, "null"] {
			#expect(try kinds(#"{"moderated":true,"display":"# + display + "}") == [.systemNotice("This message is unavailable.")])
		}
	}

	@Test func terminalOutputAndFailures() throws {
		let items = try decode(#"{"id":"c","type":"commandExecution","command":"pwd","status":"completed","aggregatedOutput":"out","exitCode":2}"#)
		guard case .toolUse(let use) = items.first?.kind, case .toolResult(let result) = items.last?.kind else {
			Issue.record("Expected paired command and output"); return
		}
		#expect(use.payload == .bash(BashCommand(command: "pwd")))
		#expect(result.toolUseId == use.id && result.isError && result.text == "out")
		#expect(items.last?.date == finish)
		#expect(try decode(#"{"id":"p","type":"commandExecution","command":"pwd","status":"inProgress"}"#).count == 1)
	}

	@Test func patchIncludesEveryFileAndHunk() throws {
		let items = try decode(#"{"id":"p","type":"fileChange","status":"completed","changes":[{"path":"old","kind":{"type":"delete"},"diff":"-literal\n"},{"path":"new","kind":{"type":"add"},"diff":"+literal\n"},{"path":"existing","kind":{"type":"update"},"diff":"--- a/existing\n+++ b/existing\n@@ -1 +1 @@\n-left\n+right\n@@ -9 +9 @@\n-before\n+after\n"}]}"#)
		#expect(items.count == 6)
		#expect(Set(items.map(\.id)).count == 6)
		let payloads = items.compactMap { if case .toolUse(let use) = $0.kind { use.payload } else { nil } }
		#expect(payloads == [
			.edit(FileEdit(filePath: "old", oldString: "-literal\n", newString: "")),
			.write(filePath: "new", content: "+literal\n"),
			.multiEdit(filePath: "existing", edits: [
				FileEdit(filePath: "existing", oldString: "left\n", newString: "right\n"),
				FileEdit(filePath: "existing", oldString: "before\n", newString: "after\n")
			])
		])
	}

	@Test func generatedImageKeepsItsSavedPath() throws {
		let items = try decode(#"{"id":"i","type":"imageGeneration","result":"encoded image bytes","savedPath":"/tmp/output.png","status":"completed"}"#)
		guard case .toolUse(let use) = items.first?.kind, case .toolResult(let result) = items.last?.kind else {
			Issue.record("Expected image tool and result"); return
		}
		#expect(result.text == "/tmp/output.png")
		#expect(use.input["result"] == nil)
	}

	@Test func functionAndConnectorResults() throws {
		let output = try decode(#"{"id":"o","type":"functionCallOutput","name":"read","output":[{"type":"input_text","text":"contents"},{"type":"input_image","image_url":"large"}]}"#)
		guard case .toolResult(let result) = output.last?.kind else { Issue.record("Missing output"); return }
		#expect(result.text == "contents")
		let failure = try decode(#"{"id":"m","type":"mcpToolCall","server":"places","tool":"search","arguments":{},"status":"failed","error":{"message":"Unavailable"}}"#)
		guard case .toolResult(let result) = failure.last?.kind else { Issue.record("Missing error"); return }
		#expect(result.isError && result.text == "Unavailable")
	}
}
