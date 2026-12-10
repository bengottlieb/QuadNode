import Foundation

/// How the session list orders projects. Raw values are persisted (user defaults): never rename them.
public enum SessionSortOrder: String, Sendable, Hashable, Codable, CaseIterable {
	/// By each project's newest session.
	case recent
	/// By project name, A–Z.
	case alphabetical
}

/// How the session list groups sessions when sorting by recent. Raw values are persisted (user defaults): never rename them.
public enum SessionGrouping: String, Sendable, Hashable, Codable, CaseIterable {
	/// Sessions grouped by project (`SessionTree`).
	case project
	/// One flat list under date headers (`SessionDateSections`).
	case session
}
