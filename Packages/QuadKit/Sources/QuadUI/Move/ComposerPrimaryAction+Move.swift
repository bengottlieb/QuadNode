import SwiftUI
import QuadLink
import QuadModels
import QuadSessions

#if os(macOS)
	/// "Move to this Mac…", what the remote composer's button (or the follow-only line's) becomes while ⌥ is held: only
	/// when the session's Mac says whether it can move (`SessionLiveState.move`; an older QuadNode there says nothing),
	/// disabled with its reason as the tooltip while it can't. Opens `MoveSessionSheet`.
	extension ComposerPrimaryAction {
		@MainActor static func move(workspace: Workspace, state: SessionLiveState, remote: RemoteSession, title: String) -> ComposerPrimaryAction? {
			guard let move = state.move else { return nil }
			let reason: String? = if case .blocked(let reason) = move { reason.isEmpty ? SessionMoveText.notMovable : reason } else { nil }
			let help = reason ?? "Continue this session on this Mac. \(remote.nodeName) won't continue it until you reclaim it there."
			return ComposerPrimaryAction(title: MoveSessionText.moveTitle, systemImage: "laptopcomputer.and.arrow.down", isEnabled: reason == nil, help: help) {
				workspace.requestMove(of: remote, title: title)
			}
		}
	}
#endif
