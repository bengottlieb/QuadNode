import Foundation
import Testing
import QuadSessions
@testable import QuadUI

/// Filter-bar counts and choices, single-branch flattening and expansion storage, over the demo sessions.
@MainActor struct SidebarFilterTests {
	private func demoWorkspace() async -> Workspace {
		let workspace = Workspace(store: DemoSessionStore(), metadata: SessionMetadataStore(entries: DemoFixtures.metadata(now: .now)), projects: DemoFixtures.projects)
		await workspace.refresh()
		await workspace.projectResolution?.value
		return workspace
	}

	@Test func countsKeepTheRestOfTheFilter() async {
		let workspace = await demoWorkspace()
		#expect(workspace.count(in: nil) == 14)
		#expect(workspace.count(in: .expensive) == 3)
		#expect(workspace.count(in: .pinned) == 2)
		#expect(workspace.count(withTag: "ui") == 3)
		workspace.toggleFilterTag("ui")
		#expect(workspace.count(in: nil) == 3)
		#expect(workspace.count(in: .expensive) == 1)
		#expect(workspace.count(withTag: "bug") == 2)
		#expect(workspace.count(withTag: "ui") == 3)
		workspace.filter.searchText = "footer"
		#expect(workspace.count(withTag: "bug") == 2)
		#expect(workspace.count(in: .expensive) == 0)
	}

	@Test func clearingKeepsTheSearch() async {
		let workspace = await demoWorkspace()
		workspace.filter = SessionFilter(collection: .done, tags: ["ui"], searchText: "fix")
		#expect(workspace.hasNarrowingFilter)
		workspace.clearNarrowingFilter()
		#expect(!workspace.hasNarrowingFilter)
		#expect(workspace.filter == SessionFilter(collection: .active, searchText: "fix"))
		workspace.filter.collection = nil
		#expect(workspace.hasNarrowingFilter)
		workspace.clearNarrowingFilter()
		#expect(workspace.filter.collection == .active)
		workspace.toggleFilterTag("ui")
		workspace.toggleFilterTag("ui")
		#expect(workspace.filter.tags.isEmpty)
	}

	@Test func activeIsTheDefaultAndCombinesWithTagsAndSearch() async {
		let workspace = await demoWorkspace()
		#expect(workspace.filter.collection == .active)
		workspace.sessions[0].isArchived = true
		let archivedID = workspace.sessions[0].id
		#expect(workspace.count(in: .active) == workspace.count(in: nil) - 1)
		workspace.toggleFilterTag("ui")
		workspace.filter.searchText = "a"
		let listed = workspace.filtered(workspace.filter).map(\.id)
		#expect(!listed.contains(archivedID))
		#expect(listed.count == workspace.count(in: .active))
	}

	@Test func selectedTagsComeFirstAndStayOfferedAfterTheirLastUse() async {
		let workspace = await demoWorkspace()
		#expect(workspace.filterTags == ["ui", "bug", "refactor", "tests"])
		workspace.toggleFilterTag("refactor")
		#expect(workspace.filterTags == ["refactor", "ui", "bug", "tests"])
		workspace.toggleFilterTag("refactor")
		workspace.toggleFilterTag("tests")
		workspace.metadata.setTags([], for: "demo-live")
		#expect(workspace.filterTags == ["tests", "ui", "bug", "refactor"])
		workspace.toggleFilterTag("tests")
		#expect(workspace.filterTags == ["ui", "bug", "refactor"])
	}

	@Test func projectsListTheirSessionsNewestFirstAcrossBranches() async throws {
		let workspace = await demoWorkspace()
		let projects = Dictionary(uniqueKeysWithValues: workspace.sessionTree().projects.map { ($0.key.displayName, $0) })
		let demo = try #require(projects["Demo"])
		#expect(Set(demo.sessions.compactMap(\.gitBranch)).count > 1)
		#expect(demo.sessions.map(\.modified) == demo.sessions.map(\.modified).sorted(by: >))
		#expect(projects["Notes"]?.sessions.map(\.id) == ["demo-notes"])
		#expect(projects["Scratch"]?.sessions.map(\.id) == ["demo-scratch"])
	}

	@Test func disclosureRowsAreTheProjects() async {
		let tree = await demoWorkspace().sessionTree()
		#expect(tree.disclosureIDs == Set(tree.projects.map(\.id)))
	}

	@Test func expansionRoundTripsThroughStorage() {
		var expansion = SidebarExpansion()
		#expect(expansion.isExpanded("/a"))
		expansion.set("/a", expanded: false)
		expansion.set("/a#main", expanded: false)
		expansion.set("/a#main", expanded: true)
		let restored = SidebarExpansion(stored: expansion.stored)
		#expect(restored == expansion)
		#expect(!restored.isExpanded("/a"))
		#expect(restored.isExpanded("/a#main"))
		#expect(SidebarExpansion(stored: "").collapsed.isEmpty)
	}

	@Test func expansionReadsIdsStoredWithTheirKind() {
		let restored = SidebarExpansion(stored: "repo:/a\nrepo:/a#main\nfolder:/b\nscratch:")
		#expect(restored.collapsed == ["/a", "/a#main", "/b", "scratch:"])
	}
}
