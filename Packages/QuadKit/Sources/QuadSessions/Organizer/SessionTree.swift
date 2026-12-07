import Foundation

/// Sessions as a project → branch → session tree, plus the pinned sessions listed separately on top
/// (pinned sessions also stay in the tree). Everything is ordered newest first (projects A–Z when sorting alphabetically);
/// the scratch group comes last.
public struct SessionTree: Sendable {
	public struct Branch: Sendable, Identifiable {
		public let projectID: String
		/// nil: the transcript records no branch (outside a repo, or detached).
		public let branch: String?
		/// Newest first.
		public let sessions: [SessionSummary]

		public var id: String { "\(projectID)#\(branch ?? "")" }
		public var name: String { branch ?? "No branch" }
		public var count: Int { sessions.count }
		public var newest: Date { sessions.first?.modified ?? .distantPast }
	}

	public struct Project: Sendable, Identifiable {
		public let key: ProjectKey
		/// Ordered by their newest session.
		public let branches: [Branch]

		public var id: String { key.id }
		public var count: Int { branches.reduce(0) { $0 + $1.count } }
		public var newest: Date { branches.first?.newest ?? .distantPast }
	}

	public let pinned: [SessionSummary]
	public let projects: [Project]

	public var isEmpty: Bool { projects.isEmpty }

	/// `project` is usually `RepoResolver.project(for:)`; `isPinned` reads `SessionMetadataStore`. `order` decides only the
	/// projects' order (branches and sessions stay newest first).
	public init(sessions: [SessionSummary], project: (SessionSummary) -> ProjectKey, isPinned: (SessionSummary) -> Bool = { _ in false }, order: SessionSortOrder = .recent) {
		let newestFirst = sessions.sorted(by: Self.newerFirst)
		pinned = newestFirst.filter(isPinned)
		// Grouped by id: a cwd still resolving (a folder key) joins the repository already found at the same path.
		projects = Dictionary(grouping: newestFirst.map { (session: $0, key: project($0)) }, by: \.key.id)
			.map { _, members in
				let key = members.first { $0.key.kind == .repo }?.key ?? members[0].key
				return Project(key: key, branches: Self.branches(of: members.map(\.session), projectID: key.id))
			}
			.sorted { lhs, rhs in
				if (lhs.key.kind == .scratch) != (rhs.key.kind == .scratch) { return rhs.key.kind == .scratch }
				let byName = lhs.key.displayName.localizedStandardCompare(rhs.key.displayName)
				if order == .alphabetical, byName != .orderedSame { return byName == .orderedAscending }
				if lhs.newest != rhs.newest { return lhs.newest > rhs.newest }
				return byName == .orderedAscending
			}
	}

	/// `sessions` is already newest first, and grouping keeps that order within each branch.
	private static func branches(of sessions: [SessionSummary], projectID: String) -> [Branch] {
		Dictionary(grouping: sessions, by: \.gitBranch)
			.map { Branch(projectID: projectID, branch: $0.key, sessions: $0.value) }
			.sorted { lhs, rhs in
				if lhs.newest != rhs.newest { return lhs.newest > rhs.newest }
				return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
			}
	}

	static func newerFirst(_ lhs: SessionSummary, _ rhs: SessionSummary) -> Bool {
		lhs.modified != rhs.modified ? lhs.modified > rhs.modified : lhs.id < rhs.id
	}
}
