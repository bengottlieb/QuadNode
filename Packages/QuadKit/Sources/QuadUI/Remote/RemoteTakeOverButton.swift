import SwiftUI
import QuadLink
import QuadModels

/// Where "Take Over" stands for a session another app has open on its Mac (docs/protocol.md §7): from the live
/// state's `takeOver` and the prompt-less `takeOver` command this Mac sent, if any.
enum RemoteTakeOverPhase: Hashable {
	case available
	/// Its Mac's reason it can't be taken over now.
	case blocked(String)
	/// Sent and not refused; it stays so until the live state says the session is hosted there.
	case inProgress

	/// Nil when no takeover applies: the session is hosted there, can't be controlled at all, or its Mac doesn't say.
	init?(_ state: SessionLiveState, sent status: SentCommand.Status?, nodeName mac: String) {
		guard state.reason == .notHosted, let takeOver = state.takeOver else { return nil }
		switch (status, takeOver) {
		case (.sending?, _), (.done?, _): self = .inProgress
		case (_, .available): self = .available
		case (_, .blocked(let reason)): self = .blocked(reason.isEmpty ? RemoteControlText.takeOverBlocked(mac) : reason)
		}
	}
}

/// "Take Over" beside the remote composer's Send (or the follow-only line): continues the session in QuadNode on its
/// Mac, sending the composer's message along when there is one (`sendsDraft`, as Send does) and otherwise no prompt,
/// after which the follower controls it like any hosted session. Its caption names the Mac (the tooltip); disabled with
/// the reason as the tooltip while blocked, and with a spinner while it's under way.
struct RemoteTakeOverButton: View {
	let phase: RemoteTakeOverPhase
	let nodeName: String
	var sendsDraft = false
	let takeOver: () -> Void

	var body: some View {
		let isAvailable = phase == .available
		// A disabled NSControl gets no tooltip: the button ignores the mouse and its container carries the tooltip.
		HStack {
			Button(action: takeOver) {
				Label {
					Text(phase == .inProgress ? RemoteControlText.takingOverTitle : RemoteControlText.takeOverTitle)
				} icon: {
					RemoteTakeOverIcon(isInProgress: phase == .inProgress)
				}
			}
			.labelStyle(.titleAndIcon)
			.buttonStyle(.bordered)
			.disabled(!isAvailable)
			.allowsHitTesting(isAvailable)
		}
		.contentShape(Rectangle())
		.help(RemoteControlText.takeOverHelp(phase, nodeName: nodeName, sendsDraft: sendsDraft))
	}
}

private struct RemoteTakeOverIcon: View {
	let isInProgress: Bool

	var body: some View {
		if isInProgress {
			ProgressView().controlSize(.small)
		} else {
			Image(systemName: "arrow.right.circle")
		}
	}
}
