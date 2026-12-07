import Foundation
import Testing
import QuadSessions
@testable import QuadUI

/// Open Quickly's project filter and panel, over the demo sessions (projects Demo, Website, Notes and Scratch).
@MainActor struct OpenQuicklyTests {
	private func demoWorkspace() async -> Workspace {
		let workspace = Workspace(store: DemoSessionStore(), metadata: SessionMetadataStore(entries: DemoFixtures.metadata(now: .now)), projects: DemoFixtures.projects)
		await workspace.refresh()
		await workspace.projectResolution?.value
		return workspace
	}

	private func projectID(_ name: String, in workspace: Workspace) -> String {
		workspace.sessionTree(SessionFilter()).projects.first { $0.key.displayName == name }!.id
	}

	private func listedIDs(_ workspace: Workspace) -> Set<String> {
		Set(workspace.filtered(workspace.filter).map(\.id))
	}

	@Test func projectFilterIgnoresTheCollectionButKeepsTagsAndSearch() async {
		let workspace = await demoWorkspace()
		let notes = projectID("Notes", in: workspace)
		let website = projectID("Website", in: workspace)
		workspace.filter.collection = .pinned
		#expect(!listedIDs(workspace).contains("demo-notes"))
		workspace.filter.projectIDs = [notes]
		#expect(listedIDs(workspace) == ["demo-notes"])
		workspace.filter.projectIDs = [website]
		#expect(listedIDs(workspace) == ["demo-devserver", "demo-stalled", "demo-unguarded", "demo-web", "demo-redesign", "demo-scaffold"])
		workspace.filter.tags = ["ui"]
		#expect(listedIDs(workspace) == ["demo-web", "demo-redesign"])
		workspace.filter.searchText = "footer"
		#expect(listedIDs(workspace) == ["demo-web"])
		workspace.filter.projectIDs = []
		#expect(listedIDs(workspace).isEmpty)
	}

	@Test func noProjectFilterBehavesAsBefore() async {
		let workspace = await demoWorkspace()
		#expect(workspace.filter.projectIDs == nil)
		let expected = SessionFilter(collection: .active).apply(to: workspace.sessions, metadata: { workspace.metadata.metadata(for: $0.id) }, activity: workspace.activity(for:))
		#expect(workspace.filtered(workspace.filter).map(\.id) == expected.map(\.id))
		#expect(SessionFilter().isEmpty)
		#expect(!SessionFilter(projectIDs: []).isEmpty)
	}

	@Test func clearFiltersRemovesTheProjectFilter() async {
		let workspace = await demoWorkspace()
		#expect(!workspace.hasNarrowingFilter)
		workspace.filter.projectIDs = [projectID("Demo", in: workspace)]
		#expect(workspace.hasNarrowingFilter)
		workspace.clearNarrowingFilter()
		#expect(workspace.filter.projectIDs == nil)
		#expect(!workspace.hasNarrowingFilter)
	}

	@Test func typingPreviewsAndCommitKeepsOneProject() async throws {
		let workspace = await demoWorkspace()
		workspace.filter.searchText = "fix"
		let saved = workspace.filter
		workspace.showOpenQuickly()
		let opened = try #require(workspace.openQuickly)
		#expect(opened.results.map(\.key.displayName) == ["Demo", "Website", "Scratch", "Notes"])
		#expect(workspace.filter == saved)
		workspace.updateOpenQuickly(query: "e")
		let matching = try #require(workspace.openQuickly).results
		#expect(matching.count > 1)
		#expect(workspace.filter.projectIDs == Set(matching.map(\.id)))
		workspace.updateOpenQuickly(query: "WEB")
		#expect(workspace.filter.projectIDs == [projectID("Website", in: workspace)])
		#expect(workspace.filter.searchText == "fix")
		workspace.updateOpenQuickly(query: "")
		#expect(workspace.filter == saved)
		workspace.updateOpenQuickly(query: "e")
		workspace.moveOpenQuicklyHighlight(by: 1)
		let highlighted = matching[1].id
		workspace.commitOpenQuickly()
		#expect(workspace.openQuickly == nil)
		var expected = saved
		expected.projectIDs = [highlighted]
		#expect(workspace.filter == expected)
	}

	@Test func theSameQueryAgainKeepsTheHighlight() async throws {
		let workspace = await demoWorkspace()
		workspace.showOpenQuickly()
		workspace.updateOpenQuickly(query: "e")
		workspace.moveOpenQuicklyHighlight(by: 1)
		let highlighted = try #require(workspace.openQuickly).results[1].id
		workspace.updateOpenQuickly(query: "e")
		#expect(workspace.openQuickly?.highlighted == 1)
		workspace.commitOpenQuickly()
		#expect(workspace.filter.projectIDs == [highlighted])
	}

	@Test func cancelRestoresTheFilterSavedAtOpen() async {
		let workspace = await demoWorkspace()
		workspace.filter.projectIDs = [projectID("Notes", in: workspace)]
		let saved = workspace.filter
		workspace.showOpenQuickly()
		workspace.updateOpenQuickly(query: "demo")
		#expect(workspace.filter.projectIDs == [projectID("Demo", in: workspace)])
		workspace.cancelOpenQuickly()
		#expect(workspace.openQuickly == nil)
		#expect(workspace.filter == saved)
	}

	@Test func arrowsStopAtTheEnds() async {
		let workspace = await demoWorkspace()
		workspace.showOpenQuickly()
		#expect(workspace.openQuickly?.highlighted == 0)
		workspace.moveOpenQuicklyHighlight(by: -1)
		#expect(workspace.openQuickly?.highlighted == 0)
		workspace.moveOpenQuicklyHighlight(by: 10)
		#expect(workspace.openQuickly?.highlighted == 3)
		workspace.updateOpenQuickly(query: "zzz")
		workspace.moveOpenQuicklyHighlight(by: 1)
		#expect(workspace.openQuickly?.highlighted == 0)
		workspace.commitOpenQuickly()
		#expect(workspace.openQuickly == nil)
		#expect(workspace.filter == SessionFilter(collection: .active))
	}
}
