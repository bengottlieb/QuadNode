import SwiftUI
import QuadModels
import QuadSessions

/// In place of the remote composer while a session on another Mac can only be followed (docs/protocol.md §7): the one
/// line why, with "Take Over" (disabled with the reason, or in progress) and, on macOS, "Move to this Mac…" beside it;
/// above it the refusal of the takeover or reload this Mac sent last, if any.
struct RemoteFollowOnlyBar: View {
	let state: SessionLiveState
	let remote: RemoteSession
	let workspace: Workspace
	let title: String
	let problem: String?
	let takeOverPhase: RemoteTakeOverPhase?
	let takeOver: () -> Void

	var body: some View {
		if let problem {
			RemoteControlLine(text: problem, systemImage: "exclamationmark.triangle")
				.background(.bar)
		}
		HStack {
			RemoteNoteBar(text: Text(RemoteControlText.followOnly(state, remote: remote)), systemImage: "eye")
			if let takeOverPhase {
				RemoteTakeOverButton(phase: takeOverPhase, nodeName: remote.nodeName, takeOver: takeOver)
					.padding(.trailing)
			}
			#if os(macOS)
				RemoteMoveButton(workspace: workspace, state: state, remote: remote, title: title)
					.padding(.trailing)
			#endif
		}
		.background(.bar)
	}
}
