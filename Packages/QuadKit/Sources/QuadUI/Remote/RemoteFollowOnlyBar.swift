import SwiftUI
import QuadModels
import QuadSessions

/// In place of the remote composer while a session on another Mac can only be followed (docs/protocol.md §7): the one
/// line why, with its one button beside it (`ComposerPrimaryAction.remote`: "Take Over", disabled with the reason or in
/// progress, or with ⌥ held "Move to this Mac…"), if any; above it the refusal of the takeover or reload this Mac sent
/// last, if any.
struct RemoteFollowOnlyBar: View {
	let state: SessionLiveState
	let remote: RemoteSession
	let problem: String?
	let primary: ComposerPrimaryAction?

	var body: some View {
		if let problem {
			RemoteControlLine(text: problem, systemImage: "exclamationmark.triangle")
				.background(.bar)
		}
		HStack {
			RemoteNoteBar(text: Text(RemoteControlText.followOnly(state, remote: remote)), systemImage: "eye")
			if let primary {
				ComposerPrimaryButton(primary: primary)
					.buttonStyle(.bordered)
					.padding(.trailing)
			}
		}
		.background(.bar)
	}
}
