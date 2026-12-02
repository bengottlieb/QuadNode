import SwiftUI

/// Which rows of a transcript are expanded, keyed by row id (plus a suffix for a part of a row), so expansion
/// survives live updates, lazy-list recycling and switching transcript modes.
@Observable final class ExpansionState {
	private var expanded: Set<String> = []

	func isExpanded(_ id: String) -> Bool { expanded.contains(id) }

	func toggle(_ id: String) {
		if expanded.remove(id) == nil { expanded.insert(id) }
	}
}

/// A view's expanded flag: kept in the environment's `ExpansionState` under `id`, else (no store, no id) locally.
@propertyWrapper struct Expanded: DynamicProperty {
	let id: String?
	@Environment(ExpansionState.self) private var store: ExpansionState?
	@State private var local = false

	init(id: String?) {
		self.id = id
	}

	var wrappedValue: Bool {
		guard let id, let store else { return local }
		return store.isExpanded(id)
	}

	var projectedValue: Expanded { self }

	func toggle() {
		withAnimation(.snappy) {
			if let id, let store { store.toggle(id) } else { local.toggle() }
		}
	}
}

/// The disclosure chevron: points right when collapsed, down when expanded.
struct ExpansionChevron: View {
	let isExpanded: Bool

	var body: some View {
		Image(systemName: "chevron.right")
			.font(.caption.weight(.semibold))
			.foregroundStyle(.secondary)
			.rotationEffect(.degrees(isExpanded ? 90 : 0))
			.accessibilityHidden(true)
	}
}
