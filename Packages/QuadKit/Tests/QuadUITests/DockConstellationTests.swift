import Foundation
import Testing
import QuadSessions
@testable import QuadUI

/// Which sessions the Dock tile's four nodes show, and its badge.
struct DockConstellationTests {
	@Test func nothingRelevantIsTheIdleIcon() {
		#expect(DockConstellation(phases: []) == .idle)
		#expect(DockConstellation(phases: [.inactive, .idle, .stale, .idle]) == .idle)
		#expect(!DockConstellation.idle.hasWorking)
	}

	@Test func needsYouComesBeforeWorking() {
		let state = DockConstellation(phases: [.inFlight, .idle, .waitingForYou, .backgroundWork])
		#expect(state.nodes == [.needsYou, .working, .working, .idle])
		#expect(state.badge == nil)
		#expect(state.hasWorking)
	}

	@Test func capsAtFourNodes() {
		let state = DockConstellation(phases: Array(repeating: .inFlight, count: 6) + [.waitingForYou])
		#expect(state.nodes == [.needsYou, .working, .working, .working])
	}

	@Test func badgeCountsNeedsYouOnlyWhenNodesOverflow() {
		#expect(DockConstellation(phases: Array(repeating: .waitingForYou, count: 4)).badge == nil)
		#expect(DockConstellation(phases: Array(repeating: .waitingForYou, count: 5)).badge == "5")
		#expect(DockConstellation(phases: [.waitingForYou, .waitingForYou] + Array(repeating: .inFlight, count: 3)).badge == "2")
		#expect(DockConstellation(phases: Array(repeating: .inFlight, count: 5)).badge == nil)
	}

	@MainActor @Test func demoWorkspaceShowsWorkingAndWaiting() async {
		let workspace = Workspace.demo()
		await workspace.refresh()
		await workspace.refreshStatuses()
		let state = workspace.dockConstellation
		#expect(state.nodes.contains(.needsYou))
		#expect(state.nodes.contains(.working))
	}
}
