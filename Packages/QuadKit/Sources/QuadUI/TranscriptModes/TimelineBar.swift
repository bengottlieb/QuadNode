import SwiftUI
import QuadModels

/// One span: colored by kind, titled when there's room, details on hover.
struct TimelineBar: View {
	let span: Timeline.Span
	@CornerRadius(.inner) private var cornerRadius

	var body: some View {
		RoundedRectangle(cornerRadius: cornerRadius)
			.fill(color.opacity(span.kind == .turn ? 0.35 : 0.8))
			.strokeBorder(span.isError ? AnyShapeStyle(.failure) : AnyShapeStyle(.clear))
			.overlay(alignment: .leading) {
				Text(span.kind == .turn ? "\(span.turnNumber). \(span.title)" : span.title)
					.font(.caption2)
					.foregroundStyle(span.kind == .turn ? AnyShapeStyle(.primary) : AnyShapeStyle(.white))
					.lineLimit(1)
					.padding(.horizontal, cornerRadius)
			}
			.clipped()
			.contentShape(.rect)
			.help(details)
	}

	private var details: String {
		var lines = [span.kind == .turn ? "Turn \(span.turnNumber): \(span.title)" : span.title]
		var timing = span.start.formatted(date: .omitted, time: .standard)
		if span.isOpen { timing += " · running" } else { timing += " · " + TurnSummary.duration(Int(span.duration * 1_000)) }
		lines.append(timing)
		if span.kind != .turn { lines.append("Turn \(span.turnNumber)") }
		if span.isError { lines.append("Failed") }
		return lines.joined(separator: "\n")
	}

	private var color: Color {
		switch span.kind {
		case .turn: .gray
		case .subagent: .pink
		case .tool(let category): Self.color(category)
		}
	}

	static func color(_ category: ToolPhrase.Category) -> Color {
		switch category {
		case .read: .blue
		case .edit: .orange
		case .command: .green
		case .search: .purple
		case .web: .teal
		case .subagent: .pink
		case .todo, .other: .gray
		}
	}
}
