import SwiftUI

/// The detail pane: the sign-in banner when the agent is signed out, then the selection's content.
public struct WorkspaceDetail: View {
	let workspace: Workspace

	public init(workspace: Workspace) {
		self.workspace = workspace
	}

	public var body: some View {
		VStack(spacing: 0) {
			#if os(macOS)
				if workspace.isSignedOut {
					SignInBanner { Task { await workspace.signIn() } }
				}
			#endif
			SelectionDetail(workspace: workspace)
		}
		#if os(macOS)
			.task { await workspace.checkAuth() }
			.onChange(of: workspace.chats.contains { $0.fold.needsSignIn }) { _, failed in
				if failed { Task { await workspace.checkAuth() } }
			}
		#endif
	}
}

/// A running chat, or a stored session's transcript (which becomes its chat once resumed in QuadNode).
struct SelectionDetail: View {
	let workspace: Workspace

	var body: some View {
		switch workspace.selection {
		case .chat(let id):
			if let chat = workspace.chat(id: id) {
				ChatScreen(model: chat, workspace: workspace)
					.id(chat.id)
			} else {
				EmptyDetail()
			}
		case .session:
			if let session = workspace.selectedSession {
				if let chat = workspace.chat(for: session) {
					ChatScreen(model: chat, workspace: workspace)
						.id(chat.id)
				} else {
					TranscriptScreen(session: session, workspace: workspace)
						.id(session.id)
				}
			} else {
				EmptyDetail()
			}
		case nil:
			EmptyDetail()
		}
	}
}

struct EmptyDetail: View {
	var body: some View {
		ContentUnavailableView("No Session Selected", systemImage: "bubble.left.and.bubble.right")
	}
}
