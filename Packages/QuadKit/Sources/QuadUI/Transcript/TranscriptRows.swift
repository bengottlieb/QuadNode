import SwiftUI

/// Collapsible model reasoning. Redacted thinking (the usual case on disk) can't be expanded.
struct ThinkingRow: View {
	let id: String
	let text: String
	let isStreaming: Bool

	var body: some View {
		if text.isEmpty {
			ThinkingLabel(text: text, isStreaming: isStreaming)
		} else {
			ExpandableRow(id: id) {
				ThinkingLabel(text: text, isStreaming: isStreaming)
			} content: {
				Text(text)
					.font(.callout)
					.foregroundStyle(.secondary)
					.textSelection(.enabled)
					.frame(maxWidth: .infinity, alignment: .leading)
			}
		}
	}
}

private struct ThinkingLabel: View {
	let text: String
	let isStreaming: Bool

	var body: some View {
		Label(isStreaming ? "Thinking…" : text.isEmpty ? "Thought (redacted)" : "Thought", systemImage: "brain")
			.font(.callout)
			.foregroundStyle(.secondary)
	}
}

/// The compacted-history summary: collapsed to one line, expandable to the full text.
struct CompactSummaryRow: View {
	let id: String
	let text: String

	var body: some View {
		ExpandableRow(id: id) {
			Label("Earlier turns summarized", systemImage: "text.append")
				.font(.callout)
				.foregroundStyle(.secondary)
		} content: {
			Text(MessageBubble.markdown(text))
				.font(.callout)
				.foregroundStyle(.secondary)
				.textSelection(.enabled)
				.frame(maxWidth: .infinity, alignment: .leading)
		}
	}
}

/// A system notice or an error line.
struct NoticeRow: View {
	let text: String
	let isError: Bool
	@Environment(\.transcriptReadingStyle) private var isReadingStyle

	var body: some View {
		if isReadingStyle {
			NoticeBox {
				Label {
					Text(text)
				} icon: {
					Image(systemName: isError ? "exclamationmark.triangle" : "info.circle")
						.foregroundStyle(isError ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
				}
				.textSelection(.enabled)
			}
		} else {
			Label(text, systemImage: isError ? "exclamationmark.triangle.fill" : "info.circle")
				.font(.callout)
				.foregroundStyle(isError ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
				.textSelection(.enabled)
				.frame(maxWidth: .infinity, alignment: isError ? .leading : .center)
		}
	}
}

/// The footnote under a finished turn: duration and cost, or the failure.
struct TurnFooter: View {
	let summary: TurnSummary

	var body: some View {
		HStack {
			if summary.isError {
				Label(summary.message ?? "The turn failed", systemImage: "xmark.octagon.fill")
					.foregroundStyle(.red)
			} else {
				Label("Turn finished", systemImage: "checkmark.circle")
			}
			Text(summary.footnote)
		}
		.font(.caption)
		.foregroundStyle(.secondary)
		.frame(maxWidth: .infinity, alignment: .center)
	}
}
