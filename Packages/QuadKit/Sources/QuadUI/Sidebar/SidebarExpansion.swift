import Foundation

/// Which projects and branches the user collapsed (everything starts expanded), as one string so it can
/// live in user defaults (`SidebarCollapsedSetting`) and survive refreshes and relaunches. Ids are `ProjectKey.id` / `SessionTree.Branch.id`.
struct SidebarExpansion: Equatable {
	private(set) var collapsed: Set<String>

	init(collapsed: Set<String> = []) {
		self.collapsed = collapsed
	}

	/// Newline-separated ids (ids never contain newlines: they are paths and branch names).
	init(stored: String) {
		collapsed = Set(stored.split(separator: "\n").map(String.init))
	}

	var stored: String { collapsed.sorted().joined(separator: "\n") }

	func isExpanded(_ id: String) -> Bool { !collapsed.contains(id) }

	mutating func set(_ id: String, expanded: Bool) {
		if expanded { collapsed.remove(id) } else { collapsed.insert(id) }
	}
}
