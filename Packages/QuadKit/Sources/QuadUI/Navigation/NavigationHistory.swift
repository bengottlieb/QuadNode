import Foundation

/// What the window shows, as far as Back and Forward are concerned: the selection, the sidebar's project filter, and
/// whether the status board replaces the detail pane. The filter's collection, tags and search text aren't part of it.
public struct NavigationLocation: Hashable, Sendable {
	public var selection: SidebarSelection?
	public var projectIDs: Set<String>?
	public var showsBoard: Bool

	public init(selection: SidebarSelection?, projectIDs: Set<String>?, showsBoard: Bool) {
		self.selection = selection
		self.projectIDs = projectIDs
		self.showsBoard = showsBoard
	}
}

/// The locations the window has shown, oldest first, and the one it shows now, as in a browser: visiting a new location
/// drops everything forward of the current one; Back and Forward move without adding entries. In memory only.
struct NavigationHistory: Equatable, Sendable {
	static let limit = 100

	private(set) var entries: [NavigationLocation] = []
	private(set) var index = -1

	var current: NavigationLocation? {
		entries.indices.contains(index) ? entries[index] : nil
	}

	/// Adds `location` after the current entry (dropping any forward of it), unless it's the current entry already.
	mutating func visit(_ location: NavigationLocation) {
		guard location != current else { return }
		entries.removeSubrange((index + 1)...)
		entries.append(location)
		if entries.count > Self.limit { entries.removeFirst(entries.count - Self.limit) }
		index = entries.count - 1
	}

	/// Puts `location` in place of the current entry (dropping any forward of it); for a change that only completes the
	/// current location, like the launch restore's selection.
	mutating func replaceCurrent(with location: NavigationLocation) {
		guard current != nil else { return visit(location) }
		entries.removeSubrange((index + 1)...)
		entries[index] = location
	}

	/// Moves to the nearest earlier entry that `canShow` accepts and that differs from the current one, and returns it.
	mutating func back(where canShow: (NavigationLocation) -> Bool) -> NavigationLocation? {
		move(to: backIndex(where: canShow))
	}

	/// Moves to the nearest later entry that `canShow` accepts and that differs from the current one, and returns it.
	mutating func forward(where canShow: (NavigationLocation) -> Bool) -> NavigationLocation? {
		move(to: forwardIndex(where: canShow))
	}

	func canGoBack(where canShow: (NavigationLocation) -> Bool) -> Bool {
		backIndex(where: canShow) != nil
	}

	func canGoForward(where canShow: (NavigationLocation) -> Bool) -> Bool {
		forwardIndex(where: canShow) != nil
	}

	private func backIndex(where canShow: (NavigationLocation) -> Bool) -> Int? {
		entries.indices.prefix(max(index, 0)).last { entries[$0] != current && canShow(entries[$0]) }
	}

	private func forwardIndex(where canShow: (NavigationLocation) -> Bool) -> Int? {
		entries.indices.dropFirst(index + 1).first { entries[$0] != current && canShow(entries[$0]) }
	}

	private mutating func move(to target: Int?) -> NavigationLocation? {
		guard let target else { return nil }
		index = target
		return entries[target]
	}
}
