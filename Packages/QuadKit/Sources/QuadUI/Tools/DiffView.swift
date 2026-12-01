import SwiftUI
import QuadModels

/// A line diff: header with the path and +/- counts, then monospaced lines tinted by kind.
/// Long diffs show their first lines until expanded.
struct DiffView: View {
	let fileDiff: FileDiff
	var collapsedLineLimit = 30
	/// Off where the file is already named above (Changes mode).
	var showsHeader = true
	@State private var isExpanded = false
	@ScaledMetric private var cornerRadius = 6
	@ScaledMetric private var inset = 4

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
			if lines.count > collapsedLineLimit {
				Button(isExpanded ? "Show less" : "Show all \(lines.count) lines") { isExpanded.toggle() }
					.transcriptLinkButtonStyle()
					.font(.caption)
					.padding(.horizontal)
					.padding(.vertical, inset)
			}
		}
		.background(.background.secondary, in: .rect(cornerRadius: cornerRadius))
		.overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(.separator))
	}
}

struct DiffHeader: View {
	let path: String
	let added: Int
	let removed: Int
	@ScaledMetric private var inset = 4

	var body: some View {
		HStack {
			Image(systemName: "doc.text")
			Text(ToolDisplay.abbreviate(path))
				.lineLimit(1)
				.truncationMode(.head)
				.help(path)
			Spacer()
			Text("+\(added)").foregroundStyle(.green)
			Text("−\(removed)").foregroundStyle(.red)
		}
		.font(.caption.monospaced())
		.padding(.horizontal)
		.padding(.vertical, inset)
	}
}

struct DiffLineRow: View {
	let line: TextDiff.Line
	@ScaledMetric private var inset = 4

	var body: some View {
		HStack(alignment: .firstTextBaseline, spacing: 0) {
			Text(marker)
				.foregroundStyle(.secondary)
				.padding(.horizontal, inset)
			Text(line.text.isEmpty ? " " : line.text)
				.textSelection(.enabled)
			Spacer(minLength: 0)
		}
		.font(.caption.monospaced())
		.background(background)
	}

	private var marker: String {
		switch line.kind {
		case .added: "+"
		case .removed: "−"
		case .unchanged: " "
		}
	}

	private var background: Color {
		switch line.kind {
		case .added: .green.opacity(0.18)
		case .removed: .red.opacity(0.18)
		case .unchanged: .clear
		}
	}
}

#if DEBUG
	#Preview("Diff") {
		DiffView(fileDiff: FileDiff(path: "/Users/me/Projects/Demo/Demo.swift", diff: TextDiff(old: "import Foundation\nlet foo = 1\nprint(foo)", new: "import Foundation\nlet bar = 1\nprint(bar)\nprint(\"done\")")))
			.padding()
	}
#endif
