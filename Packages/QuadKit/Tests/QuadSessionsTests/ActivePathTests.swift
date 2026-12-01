import Foundation
import Testing
import QuadModels

struct ActivePathTests {
	typealias B = TranscriptBuilder

	/// u1 → a1, then a dead branch (u2 → a2) and a rewind (u3 → parallel tool calls → a4).
	static let branched = [
		B.user("u1", parent: nil, "first"),
		B.assistant("a1", parent: "u1", id: "msg_1", "reply 1"),
		B.user("u2", parent: "a1", "dead prompt"),
		B.assistant("a2", parent: "u2", id: "msg_2", "dead reply"),
		B.toolUse("a2t", parent: "a2", id: "msg_2", tool: "t_dead"),
		B.toolResult("r_dead", parent: "a2t", tool: "t_dead"),
		B.lastPrompt("edited prompt", leaf: "a1"),
		B.user("u3", parent: "a1", "edited prompt"),
		B.toolUse("a3", parent: "u3", id: "msg_3", tool: "t1"),
		B.toolUse("a3b", parent: "a3", id: "msg_3", tool: "t2"),
		B.toolResult("r1", parent: "a3", tool: "t1"),
		B.toolResult("r2", parent: "a3b", tool: "t2"),
		B.assistant("a4", parent: "r2", id: "msg_4", "done"),
		B.customTitle("Branched"),
	]

	@Test func prunesDeadBranchAndKeepsParallelToolCalls() throws {
		let transcript = Transcript(sessionId: "s", entries: try B.entries(Self.branched))
		#expect(transcript.summaryTexts == ["first", "reply 1", "edited prompt", "use t1", "use t2", "result t1", "result t2", "done"])
		#expect(transcript.title == "Branched")
	}

	@Test func earlierSiblingAndItsResultAreIncludedOnTheLaterCallsBranch() throws {
		let lines = [
			B.user("u", parent: nil, "Read both"),
			B.toolUse("call1", parent: "u", id: "response", tool: "t1"),
			B.toolUse("call2", parent: "u", id: "response", tool: "t2"),
			B.toolResult("result1", parent: "call1", tool: "t1"),
			B.toolResult("result2", parent: "call2", tool: "t2"),
			B.lastPrompt("Read both", leaf: "result2"),
		]
		#expect(try Transcript.activePath(B.entries(lines)).compactMap(\.envelope?.uuid) == ["u", "call1", "call2", "result1", "result2"])
	}

	@Test func lastPromptLeafSelectsBranchEvenIfWrittenEarlier() throws {
		let lines = Self.branched + [B.user("u9", parent: "a1", "abandoned later branch"), B.lastPrompt("edited prompt", leaf: "u3")]
		let path = Transcript.activePath(try B.entries(lines))
		#expect(path.compactMap(\.envelope?.uuid) == ["u1", "a1", "u3", "a3", "a3b", "r1", "r2", "a4"])
	}

	@Test func withoutLastPromptUsesLastNonMetaEntry() throws {
		let lines = [
			B.user("u1", parent: nil, "first"),
			B.assistant("a1", parent: "u1", id: "m1", "old answer"),
			B.assistant("a1b", parent: "u1", id: "m2", "retried answer"),
			B.user("meta", parent: "a1", "<system-reminder>x</system-reminder>", meta: true),
		]
		let path = Transcript.activePath(try B.entries(lines))
		#expect(path.compactMap(\.envelope?.uuid) == ["u1", "a1b"])
	}

	@Test func followsLogicalParentAcrossCompaction() throws {
		let lines = [
			B.user("u1", parent: nil, "before"),
			B.assistant("a1", parent: "u1", id: "m1", "answer"),
			B.user("dead", parent: "u1", "dead"),
			B.lastPrompt("before", leaf: "a1"),
			B.compactBoundary("c1", logicalParent: "a1"),
			B.user("u2", parent: "c1", "after"),
		]
		let transcript = Transcript(sessionId: "s", entries: try B.entries(lines))
		#expect(transcript.summaryTexts == ["before", "answer", "Conversation compacted", "after"])
	}

	@Test func transcriptWithoutUuidsKeepsFileOrder() throws {
		let lines = [#"{"type":"user","message":{"role":"user","content":"hi"}}"#, #"{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"yo"}]}}"#]
		#expect(Transcript(sessionId: "s", entries: try B.entries(lines)).summaryTexts == ["hi", "yo"])
	}

	@Test func survivesParentCycles() throws {
		let lines = [B.user("x", parent: "y", "x"), B.user("y", parent: "x", "y")]
		#expect(Transcript.activePath(try B.entries(lines)).count == 2)
	}
}
