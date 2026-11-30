import Foundation
import Testing
import QuadModels
@testable import QuadSessions

/// Lines shaped like a desktop-app turn that ends with a `mcp__ccd_turn__wrap_up` ask (synthesized, not copied).
struct PendingAskTests {
	typealias B = TranscriptBuilder

	static func wrapUp(_ uuid: String, ask: String?, sidechain: Bool = false) -> String {
		var input: [String: Any] = ["recap": "Did the thing.", "actions": [["label": "Yes"], ["label": "Not now"]]]
		if let ask { input["ask"] = ask; input["blocked"] = true }
		let block: [String: Any] = ["type": "tool_use", "id": "toolu_\(uuid)", "name": "mcp__ccd_turn__wrap_up", "input": input]
		return B.chained("assistant", uuid, parent: nil, ["message": ["id": "msg_\(uuid)", "role": "assistant", "content": [block]], "isSidechain": sidechain])
	}

	static func dataFlow(_ uuid: String) -> String {
		B.metadata("data-flow-records", ["records": [["tool_name": "mcp__ccd_turn__wrap_up", "tool_use_id": "toolu_\(uuid)"]]])
	}

	/// The wrap_up, its tool_result, the closing text and turn-end rows, as the desktop app writes them.
	static func turnEnd(ask: String?) -> [String] {
		[wrapUp("w1", ask: ask), B.toolResult("r1", parent: "w1", tool: "toolu_w1"), dataFlow("w1"), B.assistant("a1", parent: "r1", id: "m2", "Should I push?"), B.chained("system", "sys1", parent: "a1", ["subtype": "turn_duration"])]
	}

	func scan(_ lines: [String]) -> String? {
		TranscriptScanner.PendingAsk.find(in: lines.map { Data($0.utf8) })
	}

	@Test func findsTheAskAfterToolResultAndClosingText() {
		#expect(scan([B.user("u1", parent: nil, "Ship it")] + Self.turnEnd(ask: "  Push these commits? ")) == "Push these commits?")
	}

	@Test func aTypedPromptAnswersIt() {
		#expect(scan(Self.turnEnd(ask: "Push?") + [B.user("u2", parent: "a1", "Yes, push")]) == nil)
	}

	@Test func injectedEntriesDontAnswerIt() {
		let later = [B.user("u2", parent: "a1", "<system-reminder>A session finished</system-reminder>"), B.user("u3", parent: "u2", "Caveat", meta: true), B.lastPrompt("Ship it", leaf: "a1")]
		#expect(scan(Self.turnEnd(ask: "Push?") + later) == "Push?")
	}

	@Test func theNewestWrapUpDecides() {
		#expect(scan(Self.turnEnd(ask: "Push?") + [Self.wrapUp("w2", ask: nil)]) == nil)
		#expect(scan(Self.turnEnd(ask: "") + [Self.dataFlow("w9")]) == nil)
		#expect(!TranscriptScanner.PendingAsk.mightBeWrapUp(Data(Self.dataFlow("w9").utf8)))
		#expect(scan(Self.turnEnd(ask: "Push?") + [Self.wrapUp("w3", ask: "Sub-agent?", sidechain: true)]) == "Push?")
		#expect(scan([B.user("u1", parent: nil, "Hi"), B.assistant("a1", parent: "u1", id: "m1", "Hello")]) == nil)
	}

	@Test func theListingCarriesIt() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		try fake.writeTranscript("waiting", lines: [B.user("u1", parent: nil, "Ship it")] + Self.turnEnd(ask: "Deploy now?"))
		try fake.writeTranscript("answered", lines: Self.turnEnd(ask: "Deploy now?") + [B.user("u2", parent: "a1", "Not now")])
		let sessions = try await fake.store.sessions()
		#expect(sessions.first { $0.id == "waiting" }?.pendingAsk == "Deploy now?")
		#expect(sessions.first { $0.id == "answered" }?.pendingAsk == nil)
	}
}
