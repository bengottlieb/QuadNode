import SwiftUI
import QuadLink
import QuadSessions

#if os(macOS)
	/// Under the transcript of a session this Mac gave up to another Mac: where it went and Reclaim… (a move back,
	/// `Workspace.requestReclaim`), or the reclaim's progress while it runs.
	struct MovedAwayBar: View {
		let workspace: Workspace
		let session: SessionSummary
		let away: MovedAway

		var body: some View {
			let key = TranscriptFollowKey(nodeID: away.nodeID, sessionID: session.rawID)
			if let move = workspace.nodeLink?.shownMove(for: key) {
				MoveProgressLine(move: move) { workspace.nodeLink?.cancelMove(move.moveID) }
			} else {
				HStack {
					Label(MoveSessionText.movedBar(away.displayName), systemImage: "laptopcomputer.and.arrow.down")
						.foregroundStyle(.secondary)
					Spacer()
					Button("Reclaim…", systemImage: "arrow.uturn.backward") { workspace.requestReclaim(of: session) }
						.buttonStyle(.borderedProminent)
						.disabled(workspace.nodeLink == nil)
						.help("Move this session back to this Mac from \(away.displayName)")
				}
				.padding()
				.background(.bar)
			}
		}
	}
#endif

/// "Moved to ‹Mac›" on the row of a session this Mac gave up.
struct MovedAwayBadge: View {
	let nodeName: String

	var body: some View {
		Text(MoveSessionText.movedTo(nodeName))
			.font(.caption)
			.foregroundStyle(.secondary)
			.help("This session continues on \(nodeName). Reclaim it to continue it here.")
	}
}
