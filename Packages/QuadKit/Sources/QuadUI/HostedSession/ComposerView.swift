import SwiftUI

/// Multi-line prompt field in a rounded, hairline-bordered box with its controls inside, like the desktop app's.
/// ⌘↩ sends; while a turn runs, Stop interrupts it.
struct ComposerView: View {
	@Bindable var model: HostedSession
	let workspace: Workspace?
	@ScaledMetric private var cornerRadius = 12
	@ScaledMetric private var fieldPadding = 10

	var body: some View {
		HStack(alignment: .bottom) {
			TextField("Message the agent", text: $model.draft, axis: .vertical)
				.lineLimit(1...10)
				.textFieldStyle(.plain)
				.padding(.vertical, fieldPadding / 2)
			if let workspace {
				ShowInDesktopAppButton(workspace: workspace, sessionID: workspace.desktopSessionID(for: model))
			}
			if model.fold.isTurnRunning {
				Button("Stop", systemImage: "stop.circle.fill", action: model.interrupt)
					.keyboardShortcut(".", modifiers: .command)
			}
			Button("Send", systemImage: "arrow.up.circle.fill", action: model.send)
				.keyboardShortcut(.return, modifiers: .command)
				.disabled(!model.canSend)
		}
		.labelStyle(.iconOnly)
		.imageScale(.large)
		.buttonStyle(.borderless)
		.padding(fieldPadding)
		.background(.background, in: .rect(cornerRadius: cornerRadius))
		.overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(.separator))
		.padding()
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
				.background(.orange.opacity(0.2), in: .rect)
		}
		.buttonStyle(.plain)
	}
}

/// "Live — read only" banner for sessions owned by another process.
struct ReadOnlyBanner: View {
	let ownerPID: Int32?

	var body: some View {
		Label(ownerPID.map { "Live — read only (running in process \(String($0)))" } ?? "Live — read only", systemImage: "dot.radiowaves.left.and.right")
			.frame(maxWidth: .infinity)
			.padding()
			.background(.green.opacity(0.15), in: .rect)
	}
}
