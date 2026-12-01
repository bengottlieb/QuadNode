import Foundation
import Testing
import QuadSessions
@testable import QuadUI

/// Re-selecting the last selected session at launch, and what gets remembered for each selection.
struct SelectionMemoryTests {
	let sessions = ["a", "b"].map { SessionSummary(id: $0, fileURL: URL(filePath: "/dev/null"), modified: .now) }

	@Test func restoresARememberedSessionThatStillExists() {
		#expect(SelectionMemory.restored(stored: "b", current: nil, sessions: sessions) == .session("b"))
	}

	@Test func ignoresAnUnknownOrEmptyID() {
		#expect(SelectionMemory.restored(stored: "gone", current: nil, sessions: sessions) == nil)
		#expect(SelectionMemory.restored(stored: "", current: nil, sessions: sessions) == nil)
	}

	@Test func keepsAnExistingSelection() {
		let hosted = SidebarSelection.hosted(UUID())
		#expect(SelectionMemory.restored(stored: "b", current: hosted, sessions: sessions) == hosted)
		#expect(SelectionMemory.restored(stored: "b", current: .session("a"), sessions: sessions) == .session("a"))
	}

	@Test func remembersStoredAndHostedSessionIDs() {
		#expect(SelectionMemory.stored(for: .session("a"), hostedSessionID: nil, previous: "b") == "a")
		#expect(SelectionMemory.stored(for: .hosted(UUID()), hostedSessionID: "c", previous: "b") == "c")
		#expect(SelectionMemory.stored(for: .hosted(UUID()), hostedSessionID: nil, previous: "b") == "b")
		#expect(SelectionMemory.stored(for: nil, hostedSessionID: nil, previous: "b") == "")
	}

	@MainActor @Test func consumesTheRestoredSelectionOnce() {
		let workspace = Workspace(store: DemoSessionStore())
		workspace.restoredSelection = .session("a")
		#expect(workspace.consumeRestoredSelection(.session("a")))
		#expect(!workspace.consumeRestoredSelection(.session("a")))
	}
}
