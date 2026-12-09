import SwiftUI

/// The detail pane: the sign-in banner when the agent is signed out, then the status board or the selection's content.
public struct WorkspaceDetail: View {
	let workspace: Workspace
	@Binding var showsBoard: Bool

	public init(workspace: Workspace, showsBoard: Binding<Bool>) {
		self.workspace = workspace
		self._showsBoard = showsBoard
	}

	public var body: some View {
		VStack(spacing: 0) {
			#if os(macOS)
				if workspace.isSignedOut, workspace.selectedSession.map({ $0.provider == .claude }) ?? true {
					SignInBanner { Task { await workspace.signIn() } }
				}
			#endif
			if showsBoard {
				SessionBoardScreen(workspace: workspace) { showsBoard = false }
			} else {
				SelectionDetail(workspace: workspace)
			}
		}
		.modifier(DesktopOpenDialogs(workspace: workspace))
		.modifier(DeleteSessionDialogs(workspace: workspace))
		#if os(macOS)
			.modifier(TakeOverAlerts(workspace: workspace))
			.modifier(MoveSessionSheets(workspace: workspace))
			.modifier(CodexReviewSheets(workspace: workspace))
			.task { await workspace.checkAuth() }
			.onChange(of: workspace.hostedSessions.contains { $0.fold.needsSignIn }) { _, failed in
				if failed { Task { await workspace.checkAuth() } }
			}
		#endif
	}
}

/// A running hosted session, or a stored session's transcript (which becomes its hosted session once resumed in QuadNode),
/// or a session on another Mac (its followed transcript, or what's known about it).
struct SelectionDetail: View {
	let workspace: Workspace

	var body: some View {
		switch workspace.selection {
		case .hosted(let id):
			if let hosted = workspace.hostedSession(id: id) {
				HostedSessionScreen(model: hosted, workspace: workspace)
					.id(hosted.id)
			} else {
				EmptyDetail()
			}
		case .session:
			if let session = workspace.selectedSession {
				if let remote = session.remote {
					RemoteTranscriptScreen(session: session, remote: remote, workspace: workspace)
						.id(session.id)
				} else if let hosted = workspace.hostedSession(for: session) {
					HostedSessionScreen(model: hosted, workspace: workspace)
						.id(hosted.id)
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
			.frame(maxWidth: .infinity, maxHeight: .infinity)
	}
}
