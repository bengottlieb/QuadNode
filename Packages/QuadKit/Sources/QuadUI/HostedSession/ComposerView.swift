import SwiftUI

/// The hosted session's composer: its draft, Send and Stop, and Show in Desktop App (`PromptComposer`).
struct ComposerView: View {
	@Bindable var model: HostedSession
	let workspace: Workspace?

	var body: some View {
		PromptComposer(draft: $model.draft, isTurnRunning: model.fold.isTurnRunning, suggestion: model.fold.promptSuggestion, canSend: model.canSend, send: model.send, stop: model.interrupt) {
			if let workspace {
				ShowInDesktopAppButton(workspace: workspace, sessionID: workspace.desktopSessionID(for: model))
			}
		}
	}
}

/// "Not signed in" banner. The whole banner is the button that starts sign-in.
struct SignInBanner: View {
	let action: () -> Void

	var body: some View {
		Button(action: action) {
			Label("The agent isn't signed in. Click to sign in.", systemImage: "person.crop.circle.badge.exclamationmark")
				.frame(maxWidth: .infinity)
				.padding()
				.background(Color.needsYou.opacity(0.2), in: .rect)
		}
		.buttonStyle(.plain)
		.help("Sign the agent in.")
	}
}

/// "Live — read only" banner for sessions owned by another process.
struct ReadOnlyBanner: View {
	let ownerPID: Int32?

	var body: some View {
		Label(ownerPID.map { "Live — read only (running in process \(String($0)))" } ?? "Live — read only", systemImage: "dot.radiowaves.left.and.right")
			.frame(maxWidth: .infinity)
			.padding()
			.background(Color.live.opacity(0.15), in: .rect)
	}
}
