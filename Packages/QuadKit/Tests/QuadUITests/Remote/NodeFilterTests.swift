import Foundation
import QuadModels
import QuadSessions
import Testing
@testable import QuadUI

/// The sidebar's node filter: clicking a Mac's capsule toggles it, it narrows with the rest of the filter, and Clear
/// Filters removes it.
@MainActor struct NodeFilterTests {
	typealias F = RemoteFixtures

	private func workspace() -> Workspace {
		F.workspace(local: [F.local("here")], nodes: [F.node("studio", sessions: [F.session("a"), F.session("b")]), F.node("laptop", sessions: [F.session("c")])])
	}

	@Test func toggleFiltersToThatNodeAndBack() {
		let workspace = workspace()
		workspace.filter.collection = nil
		workspace.toggleNodeFilter("studio")
		#expect(workspace.filter.nodeID == "studio")
		#expect(Set(workspace.filtered(workspace.filter).map(\.id)) == ["node:studio:a", "node:studio:b"])
		workspace.toggleNodeFilter("laptop")
		#expect(workspace.filtered(workspace.filter).map(\.id) == ["node:laptop:c"])
		workspace.toggleNodeFilter("laptop")
		#expect(workspace.filter.nodeID == nil)
		#expect(workspace.filtered(workspace.filter).count == 4)
	}

	@Test func countsAndTagsFollowTheNodeFilter() {
		let workspace = workspace()
		workspace.metadata.setTags(["x"], for: "node:studio:a")
		workspace.metadata.setTags(["x"], for: "node:laptop:c")
		workspace.toggleNodeFilter("studio")
		#expect(workspace.count(withTag: "x") == 1)
		#expect(workspace.count(in: nil) == 2)
	}

	@Test func clearNarrowingFilterRemovesIt() {
		let workspace = workspace()
		#expect(!workspace.hasNarrowingFilter)
		workspace.filter.searchText = "Remote"
		workspace.toggleNodeFilter("studio")
		#expect(workspace.hasNarrowingFilter)
		workspace.clearNarrowingFilter()
		#expect(!workspace.hasNarrowingFilter)
		#expect(workspace.filter == SessionFilter(collection: .active, searchText: "Remote"))
	}

	@Test func knownNodeComesFromListedSessions() {
		let workspace = workspace()
		#expect(workspace.knownNode(id: "studio")?.name == "Studio")
		#expect(workspace.knownNode(id: "gone") == nil)
	}

	@Test func notPersistedAndKeptByOpenQuickly() {
		let workspace = workspace()
		workspace.toggleNodeFilter("studio")
		#expect(SidebarFilterStorage(stored: SidebarFilterStorage(workspace.filter).stored).filter.nodeID == nil)
		workspace.showOpenQuickly()
		workspace.updateOpenQuickly(query: "App")
		#expect(workspace.filter.nodeID == "studio")
		workspace.cancelOpenQuickly()
		#expect(workspace.filter.nodeID == "studio")
	}
}
