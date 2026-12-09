import Foundation
import QuadModels
import QuadSessions
import Testing
@testable import QuadUI

/// The sort menu's Local Only: lists only this Mac's sessions, drops the node filter, isn't a narrowing filter, and
/// survives Open Quickly.
@MainActor struct LocalOnlyFilterTests {
	typealias F = RemoteFixtures

	private func workspace() -> Workspace {
		F.workspace(local: [F.local("here")], nodes: [F.node("studio", sessions: [F.session("a"), F.session("b")])])
	}

	@Test func listsOnlyLocalSessionsAndClearsTheNodeFilter() {
		let workspace = workspace()
		workspace.filter.collection = nil
		workspace.toggleNodeFilter("studio")
		workspace.setLocalOnly(true)
		#expect(workspace.filter.nodeID == nil)
		#expect(workspace.filtered(workspace.filter).allSatisfy { !$0.isRemote })
		#expect(workspace.filtered(workspace.filter).count == 1)
		workspace.setLocalOnly(false)
		#expect(workspace.filtered(workspace.filter).count == 3)
	}

	@Test func isNotANarrowingFilter() {
		let workspace = workspace()
		workspace.setLocalOnly(true)
		#expect(!workspace.hasNarrowingFilter)
		workspace.filter.tags = ["x"]
		workspace.clearNarrowingFilter()
		#expect(workspace.filter.isLocalOnly)
	}

	@Test func keptByOpenQuickly() {
		let workspace = workspace()
		workspace.setLocalOnly(true)
		workspace.showOpenQuickly()
		workspace.updateOpenQuickly(query: "App")
		#expect(workspace.filter.isLocalOnly)
		workspace.cancelOpenQuickly()
		#expect(workspace.filter.isLocalOnly)
	}
}
