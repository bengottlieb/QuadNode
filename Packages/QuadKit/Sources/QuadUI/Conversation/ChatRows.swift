import SwiftUI

/// Collapsible model reasoning. Redacted thinking (the usual case on disk) can't be expanded.
struct ThinkingRow: View {
	let text: String
	let isStreaming: Bool
	@State private var isExpanded = false

	var body: some View {
		if text.isEmpty {
			Label(isStreaming ? "Thinking…" : "Thought (redacted)", systemImage: "brain")
				.font(.callout)
				.foregroundStyle(.secondary)
		} else {
			DisclosureGroup(isExpanded: $isExpanded) {
				Text(text)
					.font(.callout)
					.foregroundStyle(.secondary)
					.textSelection(.enabled)
					.frame(maxWidth: .infinity, alignment: .leading)
			} label: {
				Label(isStreaming ? "Thinking…" : "Thought", systemImage: "brain")
					.font(.callout)
					.foregroundStyle(.secondary)
			}
		}
	}
}

/// The compacted-history summary: collapsed to one line, expandable to the full text.
struct CompactSummaryRow: View {
	let text: String
	@State private var isExpanded = false

	var body: some View {
		DisclosureGroup(isExpanded: $isExpanded) {
			Text(MessageBubble.markdown(text))
				.font(.callout)
				.foregroundStyle(.secondary)
				.textSelection(.enabled)
				.frame(maxWidth: .infinity, alignment: .leading)
		} label: {
			Label("Earlier conversation summarized", systemImage: "text.append")
				.font(.callout)
				.foregroundStyle(.secondary)
		}
	}
}

/// A system notice or an error line.
struct NoticeRow: View {
	let text: String
	let isError: Bool

	var body: some View {
		Label(text, systemImage: isError ? "exclamationmark.triangle.fill" : "info.circle")
			.font(.callout)
			.foregroundStyle(isError ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
			.textSelection(.enabled)
			.frame(maxWidth: .infinity, alignment: isError ? .leading : .center)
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
