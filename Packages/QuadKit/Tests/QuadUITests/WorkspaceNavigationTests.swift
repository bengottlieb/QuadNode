import Foundation
import Testing
import QuadSessions
@testable import QuadUI

/// What gets recorded for Back/Forward as the window's location changes, driven the way `NavigationRecording` drives it
/// (one change handler; the board it closes comes back as a second change), over the demo sessions.
@MainActor struct WorkspaceNavigationTests {
	/// The window: the workspace plus the board state the app keeps in its settings.
	@MainActor final class Window {
		let workspace: Workspace
		var showsBoard = false

		init(workspace: Workspace) {
			self.workspace = workspace
			_ = workspace.settleNavigation(from: location, to: location)
		}

		var location: NavigationLocation { workspace.location(showsBoard: showsBoard) }

		/// Makes a change, then lets the recorder see it (and the board change it makes, if any).
		func change(_ body: () -> Void) {
			let old = location
			body()
			guard location != old else { return }
			let new = location
			showsBoard = workspace.settleNavigation(from: old, to: new).showsBoard
			if location != new { _ = workspace.settleNavigation(from: new, to: location) }
		}

		func back() { change { if let target = workspace.goBack() { showsBoard = target.showsBoard } } }
		func forward() { change { if let target = workspace.goForward() { showsBoard = target.showsBoard } } }
		var entries: [NavigationLocation] { workspace.navigation.entries }
	}

	private func demoWindow() async -> Window {
		let workspace = Workspace(store: DemoSessionStore(), metadata: SessionMetadataStore(entries: DemoFixtures.metadata(now: .now)), projects: DemoFixtures.projects)
		await workspace.refresh()
		return Window(workspace: workspace)
	}

	@Test func backRestoresSelectionFilterAndBoardTogether() async {
		let window = await demoWindow()
		window.change { window.showsBoard = true }
		window.change { window.workspace.filter.projectIDs = ["p"] }
		window.change { window.workspace.selection = .session("demo-notes") }
		#expect(window.entries.count == 4)
		#expect(!window.showsBoard)
		window.back()
		#expect(window.location == NavigationLocation(selection: nil, projectIDs: ["p"], showsBoard: true))
		#expect(window.entries.count == 4)
		window.workspace.filter.searchText = "kept"
		window.back()
		window.back()
		#expect(window.location == NavigationLocation(selection: nil, projectIDs: nil, showsBoard: false))
		#expect(window.workspace.filter.searchText == "kept")
		#expect(!window.workspace.canGoBack)
		window.forward()
		window.forward()
		window.forward()
		#expect(window.location == NavigationLocation(selection: .session("demo-notes"), projectIDs: ["p"], showsBoard: false))
		#expect(!window.workspace.canGoForward)
	}

	@Test func backToABoardWithAnotherSelectionKeepsTheBoard() async {
		let window = await demoWindow()
		window.change { window.workspace.selection = .session("demo-notes") }
		window.change { window.showsBoard = true }
		window.change { window.workspace.selection = .session("demo-web") }
		#expect(!window.showsBoard)
		window.back()
		#expect(window.location == NavigationLocation(selection: .session("demo-notes"), projectIDs: nil, showsBoard: true))
		#expect(window.entries.count == 4)
	}

	@Test func openingASessionFromTheBoardIsOneEntry() async {
		let window = await demoWindow()
		window.change { window.showsBoard = true }
		window.change { window.workspace.selection = .session("demo-web"); window.showsBoard = false }
		#expect(window.entries.count == 3)
		window.change { window.showsBoard = true }
		window.change { window.workspace.selection = .session("demo-notes") }
		#expect(!window.showsBoard)
		#expect(window.entries.map(\.showsBoard) == [false, true, false, true, false])
	}

	@Test func openQuicklyRecordsOnlyItsCommit() async throws {
		let window = await demoWindow()
		window.change { window.workspace.showOpenQuickly() }
		window.change { window.workspace.updateOpenQuickly(query: "e") }
		window.change { window.workspace.updateOpenQuickly(query: "web") }
		#expect(window.entries.count == 1)
		#expect(!window.workspace.canGoBack)
		window.change { window.workspace.cancelOpenQuickly() }
		window.workspace.recordNavigation(window.location)
		#expect(window.entries.count == 1)
		window.change { window.workspace.showOpenQuickly() }
		window.change { window.workspace.updateOpenQuickly(query: "web") }
		window.change { window.workspace.commitOpenQuickly() }
		window.workspace.recordNavigation(window.location)
		#expect(window.entries.count == 2)
		#expect(try #require(window.entries.last?.projectIDs).count == 1)
	}

	@Test func theLaunchRestoreCompletesTheFirstEntry() async {
		let window = await demoWindow()
		window.change {
			window.workspace.restoredSelection = .session("demo-notes")
			window.workspace.selection = .session("demo-notes")
		}
		#expect(window.entries == [NavigationLocation(selection: .session("demo-notes"), projectIDs: nil, showsBoard: false)])
	}

	@Test func stepsSkipSessionsThatAreGone() async {
		let window = await demoWindow()
		window.change { window.workspace.selection = .session("demo-notes") }
		window.change { window.workspace.selection = .hosted(UUID()) }
		window.change { window.workspace.selection = .session("no-longer-listed") }
		window.change { window.workspace.selection = .session("demo-web") }
		window.back()
		#expect(window.workspace.selection == .session("demo-notes"))
		window.forward()
		#expect(window.workspace.selection == .session("demo-web"))
	}
}
