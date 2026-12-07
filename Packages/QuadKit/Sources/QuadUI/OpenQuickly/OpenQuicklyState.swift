import Foundation
import QuadSessions

/// The Open Quickly panel: the query, the matching projects (best first), the highlighted one, and the sidebar filter
/// as it was when the panel opened (put back on cancel, and the base every preview and commit starts from).
public struct OpenQuicklyState: Sendable, Equatable {
	public internal(set) var query = ""
	public internal(set) var results: [ProjectQuickMatch.Candidate] = []
	public internal(set) var highlighted = 0
	let savedFilter: SessionFilter

	init(savedFilter: SessionFilter) {
		self.savedFilter = savedFilter
	}

	var highlightedResult: ProjectQuickMatch.Candidate? {
		results.indices.contains(highlighted) ? results[highlighted] : nil
	}

	/// The sidebar filter while typing: the saved one, narrowed to the matching projects once there's a query.
	var previewFilter: SessionFilter {
		var filter = savedFilter
		if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { filter.projectIDs = Set(results.map(\.id)) }
		return filter
	}

	/// Moves the highlight, stopping at the first and last result.
	mutating func move(by offset: Int) {
		guard !results.isEmpty else { return }
		highlighted = min(max(highlighted + offset, 0), results.count - 1)
	}
}
