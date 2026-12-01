import SwiftUI
import QuadModels

/// Turn Outline mode: one row per turn, each expandable to the turn in Compact (without the prompt, already in the row).
struct TurnOutlineView: View {
	let outline: [TurnOutline]
	let jump: (String) -> Void

	var body: some View {
		if outline.isEmpty {
			ContentUnavailableView("No Turns", systemImage: TranscriptMode.outline.systemImage)
		} else {
			ScrollView {
				LazyVStack(alignment: .leading) {
					ForEach(outline) { entry in
						TurnOutlineRow(entry: entry, jump: jump)
						Divider()
					}
				}
				.padding()
			}
		}
	}
}

struct TurnOutlineRow: View {
	let entry: TurnOutline
	let jump: (String) -> Void
	@State private var isExpanded = false

	var body: some View {
		DisclosureGroup(isExpanded: $isExpanded) {
			VStack(alignment: .leading) {
				ForEach(TranscriptDisplayItem.compact(entry.turn.number > 0 ? Array(entry.turn.rows.dropFirst()) : entry.turn.rows)) { item in
					TranscriptItemView(item: item)
				}
				Button("Show in Compact View", systemImage: "arrow.up.forward") { jump(entry.id) }
					.transcriptLinkButtonStyle()
					.font(.caption)
			}
			.padding(.vertical)
		} label: {
			TurnOutlineLabel(entry: entry)
				.contentShape(.rect)
				.onTapGesture { withAnimation { isExpanded.toggle() } }
		}
	}
}

struct TurnOutlineLabel: View {
	let entry: TurnOutline

	var body: some View {
		HStack(alignment: .firstTextBaseline) {
			Text(entry.turn.number > 0 ? "\(entry.turn.number)" : "–")
				.monospacedDigit()
				.foregroundStyle(.secondary)
			VStack(alignment: .leading) {
				Text(entry.turn.number > 0 ? entry.prompt : "Before the first prompt")
					.fontWeight(.medium)
					.lineLimit(1)
				TurnOutlineResult(entry: entry)
			}
			Spacer()
			Text(entry.stats)
				.font(.caption.monospacedDigit())
				.foregroundStyle(.secondary)
				.lineLimit(1)
		}
	}
}

struct TurnOutlineResult: View {
	let entry: TurnOutline

	var body: some View {
		Group {
			if entry.summary?.isError == true {
				Label(entry.summary?.message ?? "The turn failed", systemImage: "xmark.octagon.fill").foregroundStyle(.red)
			} else if entry.isRunning {
				Label { Text(MessageBubble.markdown(entry.result ?? "Working…")) } icon: { Image(systemName: "ellipsis") }
			} else {
				Text(MessageBubble.markdown(entry.result ?? "No reply"))
			}
		}
		.font(.callout)
		.foregroundStyle(.secondary)
		.lineLimit(1)
	}
}
