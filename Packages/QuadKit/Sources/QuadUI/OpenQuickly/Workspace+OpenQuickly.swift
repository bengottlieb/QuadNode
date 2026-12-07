import Foundation
import QuadSessions

/// Open Quickly (⇧⌘O): finds a project by name and narrows the sidebar to it, live while typing.
extension Workspace {
	/// Shows the panel with every project listed, remembering the sidebar filter to put back on cancel.
	public func showOpenQuickly() {
		guard openQuickly == nil else { return }
		openQuickly = OpenQuicklyState(savedFilter: filter)
		updateOpenQuickly(query: "")
	}

	/// Matches `query` against every project with a listed session (whatever the sidebar's filter), highlights the best
	/// match and previews the matching projects in the sidebar. The same query again (the field writes its text back on
	/// Return) keeps the highlight where the arrows moved it.
	public func updateOpenQuickly(query: String) {
		guard var state = openQuickly else { return }
		let keepsHighlight = query == state.query
		state.query = query
		state.results = ProjectQuickMatch.matches(query, in: projectCandidates)
		state.highlighted = keepsHighlight ? min(state.highlighted, max(state.results.count - 1, 0)) : 0
		openQuickly = state
		filter = state.previewFilter
	}

	public func moveOpenQuicklyHighlight(by offset: Int) {
		openQuickly?.move(by: offset)
	}

	/// Keeps the sidebar narrowed to the highlighted project (or the one at `index`) and closes the panel; with nothing
	/// to pick, it's a cancel.
	public func commitOpenQuickly(at index: Int? = nil) {
		guard let state = openQuickly else { return }
		let result = index.flatMap { state.results.indices.contains($0) ? state.results[$0] : nil } ?? state.highlightedResult
		guard let result else { return cancelOpenQuickly() }
		var committed = state.savedFilter
		committed.projectIDs = [result.id]
		filter = committed
		openQuickly = nil
	}

	/// Closes the panel and puts the sidebar filter back as it was when the panel opened.
	public func cancelOpenQuickly() {
		guard let state = openQuickly else { return }
		filter = state.savedFilter
		openQuickly = nil
	}

	/// The project with `id` among the listed sessions (for the filter bar's chip).
	func listedProject(id: String) -> ProjectKey? {
		sessions.lazy.map(project(for:)).first { $0.id == id }
	}

	/// Every project with at least one listed session.
	private var projectCandidates: [ProjectQuickMatch.Candidate] {
		SessionTree(sessions: sessions, project: project(for:)).projects.map { ProjectQuickMatch.Candidate(key: $0.key, newest: $0.newest, count: $0.count) }
	}
}
