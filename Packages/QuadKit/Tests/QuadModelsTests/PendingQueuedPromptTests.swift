import Foundation
import Testing
@testable import QuadModels

/// A prompt the owner queued mid-turn shows from its `queue-operation` `enqueue` line until the agent takes it up
/// (docs/protocol.md §1, "Prompts sent mid-turn"), then only as the real row.
struct PendingQueuedPromptTests {
	static func turn() -> QueueLines {
		var lines = QueueLines()
		lines.user("Fix the footer")
		lines.assistant("Working on it")
		return lines
	}

	@Test func aPendingPromptShowsAtTheEnd() throws {
		var lines = Self.turn()
		lines.enqueue("also check the header")
		lines.assistant("Still working")
		#expect(try lines.shown() == ["user Fix the footer", "assistant Working on it", "assistant Still working", "queued also check the header"])
	}

	@Test func severalPendingPromptsKeepTheirOrder() throws {
		var lines = Self.turn()
		lines.enqueue("first")
		lines.enqueue("second")
		#expect(try lines.shown().suffix(2) == ["queued first", "queued second"])
	}

	@Test func aDequeuedPromptShowsOnlyAsItsUserRow() throws {
		var lines = Self.turn()
		lines.enqueue("next one")
		#expect(try lines.shown().last == "queued next one")
		lines.dequeue()
		#expect(try !lines.shown().contains("queued next one"), "the user row isn't written yet: still never both")
		lines.user("next one")
		#expect(try lines.shown() == ["user Fix the footer", "assistant Working on it", "user next one"])
	}

	@Test func anAbsorbedPromptShowsOnceWhicheverHalfComesFirst() throws {
		var lines = Self.turn()
		lines.enqueue("build it first")
		lines.absorbed("build it first", source: "c1")
		#expect(try lines.shown().filter { $0 == "queued build it first" }.count == 1)
		lines.remove("build it first", id: "c1")
		lines.assistant("Built")
		#expect(try lines.shown() == ["user Fix the footer", "assistant Working on it", "queued build it first", "assistant Built"])

		var removedFirst = Self.turn()
		removedFirst.enqueue("x")
		removedFirst.enqueue("x")
		removedFirst.remove("x", id: "c2")
		removedFirst.absorbed("x", source: "c2")
		#expect(try removedFirst.shown().filter { $0 == "queued x" }.count == 2, "one absorbed, one still pending")
	}

	@Test func aRemovedPromptDisappears() throws {
		var lines = Self.turn()
		lines.enqueue("never mind")
		lines.remove("never mind", reason: "cancelled")
		#expect(try lines.shown() == ["user Fix the footer", "assistant Working on it"])
	}

	@Test func identicalTextQueuedTwicePairsOneAtATime() throws {
		var lines = Self.turn()
		lines.enqueue("yes")
		lines.enqueue("yes")
		lines.dequeue()
		lines.user("yes")
		#expect(try lines.shown().suffix(2) == ["user yes", "queued yes"])
		lines.absorbed("yes", source: "c3")
		lines.remove("yes", id: "c3")
		#expect(try lines.shown().suffix(2) == ["user yes", "queued yes"], "the second one, absorbed")
		#expect(try Transcript(sessionId: "s", entries: lines.entries()).items.last?.id == "u6#0", "it's the attachment, not a leftover")
	}

	@Test func onlyHumanPromptsShowProvisionally() throws {
		var lines = Self.turn()
		lines.enqueue("<task-notification>\n<task-id>t1</task-id>\n<status>completed</status>\n</task-notification>")
		lines.enqueue("<agent-message from=\"helper\">done</agent-message>")
		lines.enqueue("<cross-session-message from=\"local_1\">hi</cross-session-message>")
		lines.enqueue("<system-reminder>\ncontext\n</system-reminder>")
		lines.enqueue("/compact")
		lines.enqueue(nil)
		#expect(try lines.shown() == ["user Fix the footer", "assistant Working on it"])
		#expect(try lines.shown(includesQueuedPrompts: false) == lines.shown())
	}
}
