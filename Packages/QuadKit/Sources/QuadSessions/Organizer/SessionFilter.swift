import Foundation
import QuadModels

/// The sidebar's filter: an optional smart collection, AND-ed selected tags, an optional node (only that Mac's sessions),
/// Local Only (only this Mac's sessions) and search text (case- and diacritic-insensitive over title, last prompt, cwd (a remote session's cwd on its node) and branch).
/// Open Quickly's project filter (`projectIDs`) replaces the collection while it's set; `matches` doesn't know a
/// session's project, so the caller applies that part (`Workspace.filtered(_:now:)`).
public struct SessionFilter: Sendable, Hashable {
	public var collection: SmartCollection?
	public var tags: Set<String>
	public var searchText: String
	/// `ProjectKey` ids whose sessions are listed (whatever the collection); nil: no project filter.
	public var projectIDs: Set<String>?
	/// The `NodeInfo.id` whose sessions are listed (AND-ed with the rest; this Mac's own sessions never match); nil: every Mac's.
	public var nodeID: String?
	/// Only this Mac's own sessions (no remote ones), AND-ed with the rest.
	public var isLocalOnly: Bool

	public init(collection: SmartCollection? = nil, tags: Set<String> = [], searchText: String = "", projectIDs: Set<String>? = nil, nodeID: String? = nil, isLocalOnly: Bool = false) {
		self.collection = collection
		self.tags = tags
		self.searchText = searchText
		self.projectIDs = projectIDs
		self.nodeID = nodeID
		self.isLocalOnly = isLocalOnly
	}

	public var isEmpty: Bool { collection == nil && tags.isEmpty && query.isEmpty && projectIDs == nil && nodeID == nil && !isLocalOnly }

	/// The collection unless a project filter replaces it.
	private var effectiveCollection: SmartCollection? { projectIDs == nil ? collection : nil }

	public func matches(_ session: SessionSummary, metadata: SessionMetadata, activity: SessionActivity, pendingChanges: PendingChanges? = nil, resolution: SessionResolution? = nil, now: Date = .now, calendar: Calendar = .current) -> Bool {
		if let nodeID, session.remote?.node.id != nodeID { return false }
		if isLocalOnly, session.isRemote { return false }
		if let collection = effectiveCollection, !collection.matches(session, metadata: metadata, activity: activity, pendingChanges: pendingChanges, resolution: resolution, now: now, calendar: calendar) { return false }
		guard tags.isSubset(of: metadata.tags) else { return false }
		guard !query.isEmpty else { return true }
		return [session.title, session.lastPrompt, session.cwd ?? session.remote?.session.cwd, session.gitBranch].compactMap(\.self).contains { $0.localizedStandardContains(query) }
	}

	/// The matching sessions, in their original order. `resolution` is only asked while the collection is `.unresolved`.
	public func apply(to sessions: [SessionSummary], now: Date = .now, metadata: (SessionSummary) -> SessionMetadata, activity: (SessionSummary) -> SessionActivity, pendingChanges: (SessionSummary) -> PendingChanges? = { _ in nil }, resolution: (SessionSummary) -> SessionResolution? = { _ in nil }) -> [SessionSummary] {
		guard !isEmpty else { return sessions }
		let readsResolution = effectiveCollection == .unresolved
		return sessions.filter { matches($0, metadata: metadata($0), activity: activity($0), pendingChanges: pendingChanges($0), resolution: readsResolution ? resolution($0) : nil, now: now) }
	}

	private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }
}
