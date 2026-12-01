import SwiftUI
import QuadModels

/// The turn header and one row of bars per lane, over alternating turn bands, at `scale` points per axis second.
struct TimelineLanes: View {
	let timeline: Timeline
	let scale: CGFloat
	let laneHeight: CGFloat
	let jump: (String) -> Void

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			TimelineRow(spans: timeline.turns, axis: timeline.axis, scale: scale, height: laneHeight, jump: jump)
			ForEach(timeline.lanes) { lane in
				TimelineRow(spans: lane.spans, axis: timeline.axis, scale: scale, height: laneHeight, jump: jump)
			}
		}
		.background {
			ZStack(alignment: .leading) {
				ForEach(Array(timeline.turns.enumerated()), id: \.element.id) { index, turn in
					Rectangle()
						.fill(index.isMultiple(of: 2) ? AnyShapeStyle(.quaternary.opacity(0.6)) : AnyShapeStyle(.clear))
						.frame(width: max(1, turn.duration * scale))
						.offset(x: timeline.axis.offset(turn.start) * scale)
				}
			}
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
		}
	}
}

/// One lane: bars placed by start time, at least a sliver wide.
struct TimelineRow: View {
	let spans: [Timeline.Span]
	let axis: TimelineAxis
	let scale: CGFloat
	let height: CGFloat
	let jump: (String) -> Void
	@ScaledMetric private var minimumWidth = 3
	@ScaledMetric private var inset = 3

	var body: some View {
		ZStack(alignment: .leading) {
			ForEach(spans) { span in
				let start = axis.offset(span.start) * scale
				let width = max(minimumWidth, (axis.offset(span.end) - axis.offset(span.start)) * scale)
				TimelineBar(span: span)
					.frame(width: width, height: height - 2 * inset)
					.offset(x: start)
					.onTapGesture { jump(span.turnId) }
			}
		}
		.frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: .leading)
	}
}
