import SwiftUI
import QuadModels

/// Long diffs show their first lines: clicking them or the "Show all" line expands; only "Show less" collapses.
struct DiffBody: View {
	let fileDiff: FileDiff
	let collapsedLineLimit: Int
	let showsHeader: Bool
	@Expanded var isExpanded: Bool
	@ScaledMetric private var cornerRadius = 6
	@ScaledMetric private var inset = 4

	init(fileDiff: FileDiff, collapsedLineLimit: Int, showsHeader: Bool, isExpanded: Expanded) {
		self.fileDiff = fileDiff
		self.collapsedLineLimit = collapsedLineLimit
		self.showsHeader = showsHeader
		_isExpanded = isExpanded
	}

	var body: some View {
		let lines = fileDiff.diff.lines
		let visible = isExpanded ? lines[...] : lines.prefix(collapsedLineLimit)
		VStack(alignment: .leading, spacing: 0) {
			if showsHeader {
				DiffHeader(path: fileDiff.path, added: fileDiff.diff.addedCount, removed: fileDiff.diff.removedCount)
				Divider()
			}
			VStack(alignment: .leading, spacing: 0) {
				ForEach(Array(visible.enumerated()), id: \.offset) { _, line in
					DiffLineRow(line: line)
				}
			}
			.contentShape(.rect)
			.onTapGesture { if !isExpanded, lines.count > collapsedLineLimit { $isExpanded.toggle() } }
			if lines.count > collapsedLineLimit {
				ExpansionButton(isExpanded: isExpanded, toggle: $isExpanded.toggle) {
					Text(isExpanded ? "Show less" : "Show all \(lines.count) lines")
				}
				.font(.caption)
				.foregroundStyle(.tint)
				.padding(.horizontal)
				.padding(.vertical, inset)
			}
		}
		.background(.background.secondary, in: .rect(cornerRadius: cornerRadius))
		.overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(.separator))
	}
}
