import SwiftUI

/// Monospaced output (tool results, Bash output, JSON). Text longer than `collapsedLineLimit`
/// lines shows only its first lines until expanded.
struct CollapsibleText: View {
	let text: String
	var isError = false
	var collapsedLineLimit = 12
	@State private var isExpanded = false
	@ScaledMetric private var cornerRadius = 6
	@ScaledMetric private var verticalInset = 6

	var body: some View {
		let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
		let isLong = lines.count > collapsedLineLimit
		VStack(alignment: .leading) {
			Text(isLong && !isExpanded ? lines.prefix(collapsedLineLimit).joined(separator: "\n") : text)
				.font(.caption.monospaced())
				.foregroundStyle(isError ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
				.textSelection(.enabled)
				.frame(maxWidth: .infinity, alignment: .leading)
			if isLong {
				Button(isExpanded ? "Show less" : "Show all \(lines.count) lines") { isExpanded.toggle() }
					.transcriptLinkButtonStyle()
					.font(.caption)
			}
		}
		.padding(.horizontal)
		.padding(.vertical, verticalInset)
		.background(.background.secondary, in: .rect(cornerRadius: cornerRadius))
	}
}
