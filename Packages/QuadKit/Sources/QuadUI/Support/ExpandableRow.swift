import SwiftUI

/// A header line that expands to more content. The whole header is one plain button (click anywhere on it, or
/// Space/Return when focused) with a rotating chevron; VoiceOver reads it as expanded/collapsed. The expanded
/// content never toggles: it's selectable text or has its own controls, so the header is the only way to collapse.
/// Rows with nothing to expand shouldn't use this (no chevron, no reaction). With `showsChevron` false the header
/// draws its own (`ExpansionChevron`, e.g. after its text).
struct ExpandableRow<Header: View, Content: View>: View {
	@Expanded private var isExpanded: Bool
	private let showsChevron: Bool
	private let header: Header
	private let content: () -> Content

	init(id: String?, showsChevron: Bool = true, @ViewBuilder header: () -> Header, @ViewBuilder content: @escaping () -> Content) {
		_isExpanded = Expanded(id: id)
		self.showsChevron = showsChevron
		self.header = header()
		self.content = content
	}

	var body: some View {
		VStack(alignment: .leading) {
			ExpansionButton(isExpanded: isExpanded, showsChevron: showsChevron, toggle: $isExpanded.toggle) { header }
			if isExpanded { content() }
		}
	}
}

/// The clickable part of an expandable view: chevron plus label, the whole area hit-testable.
struct ExpansionButton<Label: View>: View {
	let isExpanded: Bool
	var showsChevron = true
	let toggle: () -> Void
	@ViewBuilder let label: Label

	var body: some View {
		Button(action: toggle) {
			HStack(alignment: .firstTextBaseline) {
				if showsChevron { ExpansionChevron(isExpanded: isExpanded) }
				label
				Spacer(minLength: 0)
			}
			.contentShape(.rect)
		}
		.buttonStyle(.plain)
		.onKeyPress(.return) {
			toggle()
			return .handled
		}
		.accessibilityValue(isExpanded ? Text("Expanded") : Text("Collapsed"))
		.accessibilityHint(isExpanded ? Text("Collapses") : Text("Expands"))
	}
}
