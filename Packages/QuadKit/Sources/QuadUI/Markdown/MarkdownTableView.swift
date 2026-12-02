import SwiftUI

/// A pipe table: bold header row, hairline separators between rows; columns fit their content, cells wrap when
/// the table is wider than the column.
struct MarkdownTableView: View {
	let table: MarkdownTable
	@ScaledMetric private var rowPadding = 6
	@ScaledMetric private var columnSpacing = 16

	var body: some View {
		Grid(alignment: .topLeading, horizontalSpacing: columnSpacing, verticalSpacing: rowPadding) {
			MarkdownTableRow(cells: table.header, columns: table.columnCount)
				.bold()
			ForEach(Array(table.rows.enumerated()), id: \.offset) { _, row in
				Divider()
				MarkdownTableRow(cells: row, columns: table.columnCount)
			}
		}
		.padding(.vertical, rowPadding)
	}
}

private struct MarkdownTableRow: View {
	let cells: [String]
	let columns: Int

	var body: some View {
		GridRow {
			ForEach(0..<columns, id: \.self) { column in
				Text(MarkdownInline.attributed(column < cells.count ? cells[column] : ""))
					.fixedSize(horizontal: false, vertical: true)
					.gridColumnAlignment(.leading)
			}
		}
	}
}
