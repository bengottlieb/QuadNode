import SwiftUI

/// An agent message's Markdown as blocks: paragraphs, headings, lists, tables, code and quotes. Text is selectable.
struct MarkdownView: View {
	let text: String
	@ScaledMetric private var blockSpacing = 10
	@ScaledMetric private var lineSpacing = 3

	var body: some View {
		VStack(alignment: .leading, spacing: blockSpacing) {
			ForEach(Array(MarkdownParser.cachedBlocks(text).enumerated()), id: \.offset) { _, block in
				MarkdownBlockView(block: block)
			}
		}
		.lineSpacing(lineSpacing)
		.textSelection(.enabled)
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}

struct MarkdownBlockView: View {
	let block: MarkdownBlock
	@ScaledMetric private var headingGap = 4

	var body: some View {
		switch block {
		case .paragraph(let text):
			Text(MarkdownInline.attributed(text))
		case .heading(let level, let text):
			Text(MarkdownInline.attributed(text))
				.fontWeight(.bold)
				.readingFont(level == 1 ? .title : .body)
				.padding(.top, level <= 2 ? headingGap : 0)
		case .list(let items):
			MarkdownListView(items: items)
		case .code(_, let text):
			MarkdownCodeBlock(text: text)
		case .table(let table):
			MarkdownTableView(table: table)
		case .quote(let text):
			MarkdownQuote(text: text)
		case .rule:
			Divider()
		}
	}
}

struct MarkdownListView: View {
	let items: [MarkdownListItem]
	@ScaledMetric private var indent = 18
	@ScaledMetric private var itemSpacing = 5

	var body: some View {
		VStack(alignment: .leading, spacing: itemSpacing) {
			ForEach(Array(items.enumerated()), id: \.offset) { _, item in
				HStack(alignment: .firstTextBaseline, spacing: 0) {
					Text(item.marker)
						.monospacedDigit()
						.frame(width: indent, alignment: item.marker == "•" ? .center : .trailing)
						.padding(.trailing, indent / 3)
					Text(MarkdownInline.attributed(item.text))
				}
				.padding(.leading, indent / 2 + CGFloat(item.depth) * indent)
			}
		}
	}
}

struct MarkdownCodeBlock: View {
	let text: String
	@ScaledMetric private var cornerRadius = 8

	var body: some View {
		ScrollView(.horizontal) {
			Text(text)
				.readingFont(.code)
				.padding()
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(.fill.quaternary, in: .rect(cornerRadius: cornerRadius))
	}
}

struct MarkdownQuote: View {
	let text: String
	@ScaledMetric private var barWidth = 3

	var body: some View {
		Text(MarkdownInline.attributed(text))
			.foregroundStyle(.secondary)
			.padding(.leading)
			.overlay(alignment: .leading) {
				Rectangle().fill(.quaternary).frame(width: barWidth)
			}
	}
}
