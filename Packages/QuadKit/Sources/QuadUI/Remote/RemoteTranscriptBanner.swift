import SwiftUI
import QuadLink

/// One line above a remote session's transcript: live from that Mac (through iCloud when it isn't on this network, so
/// seconds late; read only unless it can be controlled from here), loading the latest, a saved copy (and when it was
/// last updated), or a saved copy of a transcript that Mac doesn't share. While the session moves to this Mac, the
/// move's progress (or why it failed) instead.
struct RemoteTranscriptBanner: View {
	let display: TranscriptModel.RemoteDisplay
	let nodeName: String
	var isControllable = false
	var isThroughICloud = false
	var move: IncomingMove?
	var cancelMove: () -> Void = {}

	var body: some View {
		if let move {
			MoveProgressLine(move: move, cancel: cancelMove)
		} else {
			RemoteDisplayLine(display: display, nodeName: nodeName, liveText: liveText, isThroughICloud: isThroughICloud)
		}
	}

	private var liveText: String {
		let source = isThroughICloud ? "Live from \(nodeName) through iCloud" : "Live from \(nodeName)"
		return isControllable ? source : source + " — read only"
	}
}

/// Where the followed transcript stands.
private struct RemoteDisplayLine: View {
	let display: TranscriptModel.RemoteDisplay
	let nodeName: String
	let liveText: String
	let isThroughICloud: Bool

	var body: some View {
		switch display {
		case .live:
			Label(liveText, systemImage: isThroughICloud ? "icloud" : "dot.radiowaves.left.and.right")
				.frame(maxWidth: .infinity)
				.padding()
				.background(Color.live.opacity(0.15), in: .rect)
		case .loading:
			RemoteNoteBar(text: Text("Loading the latest from \(nodeName)…"), systemImage: "arrow.triangle.2.circlepath")
		case .savedCopy(let updatedAt?):
			TimelineView(.everyMinute) { context in
				RemoteNoteBar(text: Text("\(nodeName) isn't reachable. Showing a saved copy, last updated \(ElapsedText.text(since: updatedAt, now: context.date)) ago."), systemImage: "clock")
			}
		case .savedCopy(nil):
			RemoteNoteBar(text: Text("\(nodeName) isn't reachable. Showing a saved copy."), systemImage: "clock")
		case .unavailable:
			RemoteNoteBar(text: Text("\(nodeName) doesn't share this session's transcript. Showing a saved copy."), systemImage: "eye.slash")
		case .noCopy:
			EmptyView()
		}
	}
}

/// A secondary note across the transcript, in the style of the read-only history label.
struct RemoteNoteBar: View {
	let text: Text
	let systemImage: String

	var body: some View {
		Label { text } icon: { Image(systemName: systemImage) }
			.font(.callout)
			.foregroundStyle(.secondary)
			.frame(maxWidth: .infinity)
			.padding(.vertical)
			.background(.bar)
	}
}
