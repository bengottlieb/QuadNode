import SwiftUI

/// Monospaced output (tool results, Bash output, JSON). Text longer than `collapsedLineLimit` lines shows only its
/// first lines: clicking the preview or the "Show all" line expands it; expanded, the text is selectable and only
/// the "Show less" line collapses it. `id` keys the expansion in the transcript's `ExpansionState`.
struct CollapsibleText: View {
	let text: String
	var isError = false
	var collapsedLineLimit = 12
	@Expanded private var isExpanded: Bool
	@ScaledMetric private var cornerRadius = 6
	@ScaledMetric private var verticalInset = 6

	init(text: String, isError: Bool = false, collapsedLineLimit: Int = 12, id: String? = nil) {
		self.text = text
		self.isError = isError
		self.collapsedLineLimit = collapsedLineLimit
		_isExpanded = Expanded(id: id)
	}

	var body: some View {
		let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
		let isLong = lines.count > collapsedLineLimit
		VStack(alignment: .leading) {
			if isLong && !isExpanded {
				Button(action: $isExpanded.toggle) {
					OutputText(text: lines.prefix(collapsedLineLimit).joined(separator: "\n"), isError: isError)
						.contentShape(.rect)
				}
				.buttonStyle(.plain)
				.accessibilityHidden(true)
			} else {
				OutputText(text: text, isError: isError)
					.textSelection(.enabled)
			}
			if isLong {
				ExpansionButton(isExpanded: isExpanded, toggle: $isExpanded.toggle) {
					Text(isExpanded ? "Show less" : "Show all \(lines.count) lines")
				}
				.font(.caption)
				.foregroundStyle(.tint)
			}
		}
		.padding(.horizontal)
		.padding(.vertical, verticalInset)
		.background(.background.secondary, in: .rect(cornerRadius: cornerRadius))
	}
}

private struct OutputText: View {
	let text: String
	let isError: Bool

	var body: some View {
		Text(text)
			.font(.caption.monospaced())
			.foregroundStyle(isError ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
			.frame(maxWidth: .infinity, alignment: .leading)
	}
}
