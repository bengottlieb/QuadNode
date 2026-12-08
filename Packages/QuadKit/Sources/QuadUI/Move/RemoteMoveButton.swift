import SwiftUI
import QuadLink
import QuadModels
import QuadSessions

#if os(macOS)
	/// "Move to this Mac…" beside the remote composer (or the follow-only line): shown only when the session's Mac says
	/// whether it can move (`SessionLiveState.move`; an older QuadNode there says nothing), disabled with its reason as the
	/// tooltip while it can't. Opens `MoveSessionSheet`.
	struct RemoteMoveButton: View {
		let workspace: Workspace
		let state: SessionLiveState
		let remote: RemoteSession
		let title: String

		var body: some View {
			if let move = state.move {
				let reason: String? = if case .blocked(let reason) = move { reason.isEmpty ? SessionMoveText.notMovable : reason } else { nil }
				// A disabled NSControl gets no tooltip: the button ignores the mouse and its container carries the tooltip.
				HStack {
					Button("Move to this Mac…", systemImage: "laptopcomputer.and.arrow.down") {
						workspace.requestMove(of: remote, title: title)
					}
					.labelStyle(.titleAndIcon)
					.buttonStyle(.bordered)
					.disabled(reason != nil)
					.allowsHitTesting(reason == nil)
				}
				.contentShape(Rectangle())
				.help(reason ?? "Continue this session on this Mac. \(remote.nodeName) won't continue it until you reclaim it there.")
			}
		}
	}
#endif
