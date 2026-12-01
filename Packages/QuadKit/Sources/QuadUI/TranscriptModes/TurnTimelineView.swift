import SwiftUI
import QuadModels

/// Timeline mode: turns as bands, the main agent's tool calls and each subagent on their own lanes.
/// Hovering a bar shows what it was; clicking it shows its turn in Compact.
struct TurnTimelineView: View {
	let timeline: Timeline
	let jump: (String) -> Void
	@State private var zoom = 1.0
	@ScaledMetric private var laneHeight = 24
	@ScaledMetric private var labelWidth = 150

	var body: some View {
		if timeline.isEmpty {
			ContentUnavailableView("No Timeline", systemImage: TranscriptMode.timeline.systemImage, description: Text("This transcript has no timestamps."))
		} else {
			VStack(spacing: 0) {
				TimelineControls(timeline: timeline, zoom: $zoom)
				Divider()
				GeometryReader { geometry in
					let width = max(geometry.size.width - labelWidth, laneHeight) * zoom
					ScrollView(.vertical) {
						HStack(alignment: .top, spacing: 0) {
							TimelineLabels(timeline: timeline, laneHeight: laneHeight)
								.frame(width: labelWidth)
							ScrollView(.horizontal) {
								TimelineLanes(timeline: timeline, scale: width / max(timeline.axis.length, 1), laneHeight: laneHeight, jump: jump)
									.frame(width: width, alignment: .leading)
							}
						}
						.padding(.vertical)
					}
				}
			}
		}
	}
}

/// The lane names, aligned with the lanes.
struct TimelineLabels: View {
	let timeline: Timeline
	let laneHeight: CGFloat

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			Text("Turns").frame(height: laneHeight)
			ForEach(timeline.lanes) { lane in
				Label(lane.title, systemImage: lane.id == "main" ? "person" : "person.2")
					.lineLimit(1)
					.truncationMode(.tail)
					.help(lane.title)
					.frame(height: laneHeight)
			}
		}
		.font(.caption)
		.foregroundStyle(.secondary)
		.padding(.horizontal)
	}
}

/// When the session ran, how long it was active, and the zoom.
struct TimelineControls: View {
	let timeline: Timeline
	@Binding var zoom: Double
	@ScaledMetric private var verticalInset = 6

	var body: some View {
		HStack {
			Text(caption)
				.font(.caption)
				.foregroundStyle(.secondary)
			Spacer()
			Button("Zoom Out", systemImage: "minus.magnifyingglass") { zoom = max(1, zoom / 2) }
				.disabled(zoom <= 1)
			Button("Zoom In", systemImage: "plus.magnifyingglass") { zoom = min(64, zoom * 2) }
		}
		.labelStyle(.iconOnly)
		.buttonStyle(.borderless)
		.padding(.horizontal)
		.padding(.vertical, verticalInset)
	}

	private var caption: String {
		let active = timeline.turns.reduce(0) { $0 + $1.duration }
		var text = "\(timeline.turns.count) turns · \(TurnSummary.duration(Int(active * 1_000))) active"
		if let start = timeline.turns.first?.start { text = "Started \(start.formatted(date: .abbreviated, time: .shortened)) · " + text }
		if !timeline.axis.gaps.isEmpty { text += " · idle time between turns shortened" }
		return text
	}
}
