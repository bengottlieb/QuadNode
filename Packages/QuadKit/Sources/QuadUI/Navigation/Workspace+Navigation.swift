import Foundation

/// Back and Forward through the locations the window has shown (`NavigationHistory`).
extension Workspace {
	/// The window's location, given whether the board shows (the board's state lives in the app's settings).
	func location(showsBoard: Bool) -> NavigationLocation {
		NavigationLocation(selection: selection, projectIDs: filter.projectIDs, showsBoard: showsBoard)
	}

	public var canGoBack: Bool {
		openQuickly == nil && navigation.canGoBack(where: canShow)
	}

	public var canGoForward: Bool {
		openQuickly == nil && navigation.canGoForward(where: canShow)
	}

	/// Shows the selection and project filter of the previous location that can still be shown, and returns it so the
	/// caller can show its board state in the same change.
	@discardableResult public func goBack() -> NavigationLocation? {
		guard openQuickly == nil, let target = navigation.back(where: canShow) else { return nil }
		show(target)
		return target
	}

	/// As `goBack()`, toward the newer locations.
	@discardableResult public func goForward() -> NavigationLocation? {
		guard openQuickly == nil, let target = navigation.forward(where: canShow) else { return nil }
		show(target)
		return target
	}

	/// Records the window's location after a change from `old` and returns it as it should end up: picking a session
	/// closes the board, unless the launch restore or a Back/Forward step made the change (a step lands on the current
	/// entry). Nothing is recorded while Open Quickly previews projects; the launch restore completes the first entry.
	func settleNavigation(from old: NavigationLocation, to new: NavigationLocation) -> NavigationLocation {
		var settled = new
		let selectionChanged = old.selection != new.selection
		let restored = selectionChanged && consumeRestoredSelection(new.selection)
		if selectionChanged, new.selection != nil, !restored, new != navigation.current { settled.showsBoard = false }
		guard openQuickly == nil else { return settled }
		if restored { navigation.replaceCurrent(with: settled) } else { navigation.visit(settled) }
		return settled
	}

	/// Records the location Open Quickly closed on (a commit; a cancel puts back the location it opened on).
	func recordNavigation(_ location: NavigationLocation) {
		guard openQuickly == nil else { return }
		navigation.visit(location)
	}

	/// A stored session still listed or a hosted session still running (or no selection).
	func canShow(_ location: NavigationLocation) -> Bool {
		switch location.selection {
		case .session(let id): sessions.contains { $0.id == id }
		case .hosted(let id): hostedSession(id: id) != nil
		case nil: true
		}
	}

	private func show(_ location: NavigationLocation) {
		selection = location.selection
		filter.projectIDs = location.projectIDs
	}
}
