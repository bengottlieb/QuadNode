import SwiftUI
import QuadSessions

/// A lane's header: its state symbol and name in the state's colour, the count in secondary. Every lane fits its header
/// against the longest lane name, so all lanes drop the icon or step down a font size together and titles stay whole
/// and the same size. With `onCollapse` (the expanded Done lane) the header is a button that collapses the lane.
struct BoardColumnHeader: View {
	let status: SessionBoardStatus
	let count: Int
	var onCollapse: (() -> Void)? = nil

	var body: some View {
		if let onCollapse {
			Button(action: onCollapse) {
				BoardColumnHeaderFit(status: status, count: count, isCollapsible: true)
					.contentShape(.rect)
			}
			.buttonStyle(.plain)
			.help("Collapse the \(status.displayName) lane")
		} else {
			BoardColumnHeaderFit(status: status, count: count, isCollapsible: false)
		}
	}
}

struct BoardColumnHeaderFit: View {
	let status: SessionBoardStatus
	let count: Int
	let isCollapsible: Bool

	var body: some View {
		ViewThatFits(in: .horizontal) {
			BoardColumnHeaderRow(status: status, count: count, font: .headline, showsIcon: true, isCollapsible: isCollapsible)
			BoardColumnHeaderRow(status: status, count: count, font: .headline, showsIcon: false, isCollapsible: isCollapsible)
			BoardColumnHeaderRow(status: status, count: count, font: .subheadline.weight(.semibold), showsIcon: false, isCollapsible: isCollapsible)
			BoardColumnHeaderRow(status: status, count: count, font: .footnote.weight(.semibold), showsIcon: false, isCollapsible: isCollapsible)
		}
	}
}

struct BoardColumnHeaderRow: View {
	let status: SessionBoardStatus
	let count: Int
	let font: Font
	let showsIcon: Bool
	let isCollapsible: Bool

	var body: some View {
		HStack {
			if showsIcon { Image(systemName: status.symbolName) }
			ZStack(alignment: .leading) {
				Text(SessionBoardStatus.unresolved.displayName).hidden()
				Text(status.displayName)
			}
			.lineLimit(1)
			.fixedSize()
			Spacer()
			ZStack(alignment: .trailing) {
				Text("000").hidden()
				Text(count, format: .number)
			}
			.font(.subheadline.monospacedDigit())
			.foregroundStyle(.secondary)
			.lineLimit(1)
			.fixedSize()
			if isCollapsible {
				Image(systemName: "chevron.right")
					.imageScale(.small)
					.foregroundStyle(.secondary)
			}
		}
		.font(font)
		.foregroundStyle(status.tint)
	}
}
