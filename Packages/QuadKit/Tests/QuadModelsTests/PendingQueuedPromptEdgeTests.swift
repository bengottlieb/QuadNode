import Foundation
import Testing
@testable import QuadModels

/// Pairing `queue-operation` lines that carry no id, from older CLIs, and lines that aren't what we expect.
struct PendingQueuedPromptEdgeTests {
	@Test func aDequeuePrefersPromptsOverNotifications() throws {
		var lines = PendingQueuedPromptTests.turn()
		lines.enqueue("<task-notification>\n<status>completed</status>\n</task-notification>")
		lines.enqueue("first")
		lines.enqueue("second")
		lines.dequeue()
		#expect(try lines.shown().suffix(1) == ["queued second"], "prompts go before notifications")
		lines.user("first")
		#expect(try lines.shown().suffix(2) == ["user first", "queued second"])
	}

	@Test func aDequeueMatchesItsUserRowOutOfOrder() throws {
		var lines = PendingQueuedPromptTests.turn()
		lines.enqueue("first")
		lines.enqueue("second")
		lines.dequeue()
		lines.user("second")
		#expect(try lines.shown().suffix(2) == ["user second", "queued first"])
	}

	@Test func unknownOperationsAreIgnored() throws {
		var lines = PendingQueuedPromptTests.turn()
		lines.enqueue("keep me")
		lines.queue("popAll")
		lines.queue("future", "keep me")
		#expect(try lines.shown().last == "queued keep me")
	}

	@Test func aReplayedLineCountsOnce() throws {
		var lines = PendingQueuedPromptTests.turn()
		lines.enqueue("once")
		lines.replayLast()
		lines.dequeue()
		lines.user("once")
		#expect(try lines.shown() == ["user Fix the footer", "assistant Working on it", "user once"])
	}

	@Test func olderCLIsRemoveWithoutContentOrId() throws {
		var absorbedFirst = PendingQueuedPromptTests.turn()
		absorbedFirst.enqueue("a")
		absorbedFirst.enqueue("b")
		absorbedFirst.absorbed("a")
		absorbedFirst.remove(nil)
		#expect(try absorbedFirst.shown().suffix(2) == ["queued a", "queued b"], "the remove belongs to the absorbed a")

		var removedFirst = PendingQueuedPromptTests.turn()
		removedFirst.enqueue("a")
		removedFirst.enqueue("b")
		removedFirst.remove(nil)
		removedFirst.absorbed("a")
		#expect(try removedFirst.shown().suffix(2) == ["queued a", "queued b"])
	}

	@Test func aPastedPromptShowsUnwrapped() throws {
		var lines = PendingQueuedPromptTests.turn()
		lines.enqueue("<pasted_content id=\"1\">big paste</pasted_content id=\"1\">")
		#expect(try lines.shown().last == "queued big paste")
	}

	@Test func pendingPromptsCanBeLeftOut() throws {
		var lines = PendingQueuedPromptTests.turn()
		lines.enqueue("stale")
		#expect(try lines.shown(includesQueuedPrompts: false) == ["user Fix the footer", "assistant Working on it"])
	}

	@Test func theFixtureEndsWithOnePendingPrompt() throws {
		let items = Transcript(sessionId: "s", entries: try Fixtures.transcript("transcript-queue-operations-synthesized")).items
		let prompts = items.compactMap { item -> String? in
			switch item.kind {
			case .userText(let text): "user \(text)"
			case .queuedPrompt(let text): "queued \(text)"
			default: nil
			}
		}
		#expect(prompts == ["user Fix the footer links", "queued please build it first", "user and run the tests", "queued then commit"])
		#expect(Set(items.map(\.id)).count == items.count)
	}
}
