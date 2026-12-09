import Foundation
import Testing
import QuadSessions
@testable import QuadUI

/// Dragging status-board cards: only moves into or out of Done change anything.
@MainActor struct BoardDropTests {
	let now = Date(timeIntervalSince1970: 1_800_000_000)

	func store() -> SessionMetadataStore {
		SessionMetadataStore(entries: ["done": SessionMetadata(isDone: true, doneAt: now), "open": SessionMetadata(tags: ["ui"])])
	}

	@Test func dropOnDoneMarksOpenSessionsDone() {
		let metadata = store()
		#expect(metadata.boardDropChanges(["open", "done", "new"], onto: .done) == ["open", "new"])
		#expect(metadata.applyBoardDrop(["open", "new"], onto: .done, now: now))
		#expect(metadata.metadata(for: "open") == SessionMetadata(tags: ["ui"], isDone: true, doneAt: now))
		#expect(metadata.metadata(for: "new").isDone)
	}

	@Test func dropOutOfDoneMarksNotDone() {
		for status in [SessionBoardStatus.needsYou, .running, .paused] {
			let metadata = store()
			#expect(metadata.boardDropChanges(["done", "open"], onto: status) == ["done"])
			#expect(metadata.applyBoardDrop(["done"], onto: status, now: now))
			#expect(metadata.metadata(for: "done") == SessionMetadata())
		}
	}

	@Test func dropsBetweenDerivedColumnsOrWithinDoneChangeNothing() {
		let metadata = store()
		#expect(!metadata.applyBoardDrop(["open"], onto: .paused, now: now))
		#expect(!metadata.applyBoardDrop(["done"], onto: .done, now: now))
		#expect(metadata.entries == store().entries)
	}

	@Test func dropOnUnresolvedChangesNothing() {
		let metadata = store()
		#expect(metadata.boardDropChanges(["done", "open", "new"], onto: .unresolved).isEmpty)
		#expect(!metadata.applyBoardDrop(["done", "open"], onto: .unresolved, now: now))
		#expect(metadata.entries == store().entries)
	}
}
