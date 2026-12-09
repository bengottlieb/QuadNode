import Foundation
import QuadSessions

/// Counts and choices for the sidebar's filter bar, each relative to the current `filter`.
extension Workspace {
	/// How many sessions `collection` would list with the filter's tags and search kept (nil: all sessions).
	public func count(in collection: SmartCollection?, now: Date = .now) -> Int {
		var filter = filter
		filter.collection = collection
		return filtered(filter, now: now).count
	}

	/// How many sessions the filter would list with `tag` selected too (tags are AND-ed).
	public func count(withTag tag: String, now: Date = .now) -> Int {
		var filter = filter
		filter.tags.insert(tag)
		return filtered(filter, now: now).count
	}

	/// Tags offered as chips, selected ones first (so they stay in view in the scrolling chip row): every tag in use,
	/// plus selected ones no session carries any more (so they can be deselected).
	public var filterTags: [String] {
		let visibleTags = Set(sessions.flatMap { metadata.tags(for: $0.id) })
		let inUse = metadata.allTags.filter(visibleTags.contains)
		let all = inUse + filter.tags.subtracting(inUse).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
		return all.filter(filter.tags.contains) + all.filter { !filter.tags.contains($0) }
	}

	/// The collection is not the default (Active), tags are selected, or a project or node filter is set (search text has
	/// its own clear button).
	public var hasNarrowingFilter: Bool { filter.collection != .active || !filter.tags.isEmpty || filter.projectIDs != nil || filter.nodeID != nil }

	/// Returns to the default collection (Active), no tags and no project or node filter, keeping the search text.
	public func clearNarrowingFilter() {
		filter.collection = .active
		filter.tags = []
		filter.projectIDs = nil
		filter.nodeID = nil
	}

	public func toggleFilterTag(_ tag: String) {
		if filter.tags.contains(tag) { filter.tags.remove(tag) } else { filter.tags.insert(tag) }
	}
}
