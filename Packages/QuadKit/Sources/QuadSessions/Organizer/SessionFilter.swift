import Foundation

/// The sidebar's filter: an optional smart collection, AND-ed selected tags, and search text
/// (case- and diacritic-insensitive over title, last prompt, cwd (a remote session's cwd on its node) and branch).
public struct SessionFilter: Sendable, Hashable {
	public var collection: SmartCollection?
	public var tags: Set<String>
	public var searchText: String

	public init(collection: SmartCollection? = nil, tags: Set<String> = [], searchText: String = "") {
		self.collection = collection
		self.tags = tags
		self.searchText = searchText
	}

	public var isEmpty: Bool { collection == nil && tags.isEmpty && query.isEmpty }

	public func matches(_ session: SessionSummary, metadata: SessionMetadata, activity: SessionActivity, now: Date = .now, calendar: Calendar = .current) -> Bool {
		if let collection, !collection.matches(session, metadata: metadata, activity: activity, now: now, calendar: calendar) { return false }
		guard tags.isSubset(of: metadata.tags) else { return false }
		guard !query.isEmpty else { return true }
		return [session.title, session.lastPrompt, session.cwd ?? session.remote?.session.cwd, session.gitBranch].compactMap(\.self).contains { $0.localizedStandardContains(query) }
	}

	/// The matching sessions, in their original order.
	public func apply(to sessions: [SessionSummary], now: Date = .now, metadata: (SessionSummary) -> SessionMetadata, activity: (SessionSummary) -> SessionActivity) -> [SessionSummary] {
		guard !isEmpty else { return sessions }
		return sessions.filter { matches($0, metadata: metadata($0), activity: activity($0), now: now) }
	}

	private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }
}
