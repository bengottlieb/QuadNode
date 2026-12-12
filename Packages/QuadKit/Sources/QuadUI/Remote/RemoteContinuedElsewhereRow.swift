import SwiftUI
import QuadModels

/// Above a remote session's composer while its Mac's session guard refused the last prompt because another app continued
/// the session there (`SessionLiveState.continuedElsewhere`, docs/protocol.md §7): which app, as the owner's own row
/// says, and Reload, which restarts it there on its saved transcript (`reload`), with a spinner until it's caught up.
/// The refused message goes back into an empty composer, to send again once it is.
struct RemoteContinuedElsewhereRow: View {
	let continued: SessionLiveState.ContinuedElsewhere
	let nodeName: String
	let isReloading: Bool
	let reload: () -> Void

	var body: some View {
		HStack {
			Label {
				VStack(alignment: .leading) {
					Text(RemoteControlText.continuedElsewhere(continued))
						.font(.headline)
					Text(RemoteControlText.reloadExplanation(nodeName))
						.font(.callout)
						.foregroundStyle(.secondary)
						.fixedSize(horizontal: false, vertical: true)
				}
			} icon: {
				Image(systemName: "arrow.triangle.2.circlepath")
					.foregroundStyle(.secondary)
			}
			Spacer()
			Button(action: reload) {
				Label {
					Text(isReloading ? RemoteControlText.reloadingTitle : RemoteControlText.reloadTitle)
				} icon: {
					RemoteReloadIcon(isReloading: isReloading)
				}
			}
			.buttonStyle(.borderedProminent)
			.disabled(isReloading)
			.help(RemoteControlText.reloadHelp(nodeName))
		}
		.padding()
		.cardSurface()
		.padding(.horizontal)
	}
}

private struct RemoteReloadIcon: View {
	let isReloading: Bool

	var body: some View {
		if isReloading {
			ProgressView().controlSize(.small)
		} else {
			Image(systemName: "arrow.clockwise")
		}
	}
}
