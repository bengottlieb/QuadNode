import SwiftUI
import QuadLink
import QuadModels
import SharedSettings

/// Settings of a node with no sessions of its own (the iOS remote client): how transcripts show, and the Macs it
/// reaches over the local network and iCloud. Sharing is always on there; there's nothing to start or control.
public struct RemoteClientSettingsScreen: View {
	let nodeLink: NodeLink
	@Setting(DefaultTranscriptModeSetting.self) private var transcriptMode
	@Setting(HidesTitleTagsSetting.self) private var hidesTitleTags

	public init(nodeLink: NodeLink) {
		self.nodeLink = nodeLink
	}

	public var body: some View {
		Form {
			Section {
				LabeledContent("Local network") {
					Text(nodeLink.state.statusText)
				}
				LabeledContent("iCloud") {
					Text(nodeLink.cloudState.statusText)
						.foregroundStyle(nodeLink.cloudState.isUnavailable ? .failure : .secondary)
				}
				ForEach(nodeLink.sortedRemoteNodes) { remote in
					RemoteNodeRow(remote: remote)
				}
			} header: {
				Text("Your Macs")
			} footer: {
				Text("Lists the sessions on your Macs signed in to the same iCloud account with “Share with my other Macs” on. Macs on the same network update live; others through iCloud. To send prompts and approvals, turn on “Allow my other Macs to control sessions here” on that Mac.")
			}
			Section {
				Picker("Default transcript view", selection: $transcriptMode) {
					ForEach(TranscriptMode.allCases) { mode in
						Label(mode.displayName, systemImage: mode.systemImage).tag(mode)
					}
				}
				Toggle(isOn: $hidesTitleTags) {
					Text("Hide tags at the start of session titles")
					Text("Shows “[M3S] Fix the login bug” as “Fix the login bug”.")
				}
			} header: {
				Text("Transcripts")
			}
		}
		.formStyle(.grouped)
	}
}
