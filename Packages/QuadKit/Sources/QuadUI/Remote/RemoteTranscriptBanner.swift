import SwiftUI

/// One line above a remote session's transcript: live from that Mac (read only unless it can be controlled from
/// here), loading the latest, a saved copy (and when it was last updated), or a saved copy of a transcript that Mac
/// doesn't share.
struct RemoteTranscriptBanner: View {
	let display: TranscriptModel.RemoteDisplay
	let nodeName: String
	var isControllable = false

	var body: some View {
		switch display {
		case .live:
			Label(isControllable ? "Live from \(nodeName)" : "Live from \(nodeName) — read only", systemImage: "dot.radiowaves.left.and.right")
				.frame(maxWidth: .infinity)
				.padding()
				.background(.green.opacity(0.15), in: .rect)
		case .loading:
			RemoteNoteBar(text: Text("Loading the latest from \(nodeName)…"), systemImage: "arrow.triangle.2.circlepath")
		case .savedCopy(let updatedAt?):
			RemoteNoteBar(text: Text("\(nodeName) isn't reachable. Showing a saved copy, last updated \(Text(updatedAt, style: .relative)) ago."), systemImage: "clock")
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
