import SwiftUI
import QuadLink
import QuadModels
import QuadSessions
import SharedSettings

/// The "Share with my other Macs" toggle, the link's status, and the other Macs it knows (their sessions are listed in
/// the sidebar and on the board).
struct NodeSharingSettingsSection: View {
	let nodeLink: NodeLink
	@Setting(ShareWithOtherMacsSetting.self) private var isSharing
	@Setting(AllowControlFromOtherMacsSetting.self) private var allowsControl
	@Setting(NodeColorSetting.self) private var colorName
	@Setting(DockShowsAllMacsSetting.self) private var dockShowsAllMacs
	@Setting(ShowsMenuBarItemSetting.self) private var showsMenuBarItem

	var body: some View {
		Section {
			Toggle("Share with my other Macs", isOn: $isSharing)
			Toggle("Allow my other Macs to control sessions here", isOn: $allowsControl)
				.disabled(!isSharing)
			NodeColorPicker(selection: $colorName)
				.disabled(!isSharing)
			Picker("Dock icon shows", selection: $dockShowsAllMacs) {
				Text("All my Macs").tag(true)
				Text("This Mac only").tag(false)
			}
			.disabled(!isSharing)
			#if os(macOS)
				Toggle("Show in menu bar", isOn: $showsMenuBarItem)
			#endif
			LabeledContent("Local network") {
				Text(nodeLink.state.statusText)
					.foregroundStyle(isUnavailable ? .failure : .secondary)
			}
			LabeledContent("iCloud") {
				Text(nodeLink.cloudState.statusText)
					.foregroundStyle(nodeLink.cloudState.isUnavailable ? .failure : .secondary)
			}
			if let load = nodeLink.load?.statusText() {
				LabeledContent("This Mac", value: load)
			}
			ForEach(nodeLink.sortedRemoteNodes) { remote in
				HStack {
					RemoteNodeRow(remote: remote)
					if nodeLink.canForget(nodeID: remote.id) {
						ForgetMacButton(nodeLink: nodeLink, remote: remote)
					}
				}
			}
		} header: {
			Text("Other Macs")
		} footer: {
			VStack(alignment: .leading) {
				Text("Shows the sessions running on your other Macs that are signed in to the same iCloud account, and shows them yours. Macs on the same local network update live; others update through iCloud every few minutes. Your other Macs can open a session's transcript too; it's loaded from this Mac when they open it. While sharing is on and this Mac is on power, it doesn't idle-sleep, so your other Macs can reach it; the display still sleeps and locks.")
				Text("Your other Macs show this Mac’s sessions with a label in the color you pick.")
				Text("With control allowed, prompts and approvals sent from your other Macs run tools on this Mac, in the sessions running in QuadNode here. A prompt sent to an idle session open in another app here first continues it in QuadNode, as Continue in QuadNode does.")
			}
			.foregroundStyle(.secondary)
		}
		.onChange(of: isSharing) { nodeLink.applySharingSetting() }
		.onChange(of: allowsControl) { nodeLink.applyControlSetting() }
		.onChange(of: colorName) { nodeLink.applyColorSetting() }
	}

	private var isUnavailable: Bool {
		if case .unavailable = nodeLink.state { true } else { false }
	}
}

/// One other Mac: its name, how many sessions it has and how many are working or need attention, and whether it's
/// connected now or when it was last heard from (and whether that was through iCloud), whether it's asleep or on
/// battery, and its CPU and memory load.
struct RemoteNodeRow: View {
	let remote: RemoteNode

	var body: some View {
		LabeledContent {
			if remote.isConnected {
				Text("Nearby")
			} else {
				TimelineView(.everyMinute) { context in
					let elapsed = ElapsedText.text(since: remote.receivedAt, now: context.date)
					if remote.source == .cloud {
						Text("iCloud, last seen \(elapsed) ago")
					} else {
						Text("Last seen \(elapsed) ago")
					}
				}
			}
		} label: {
			Text(remote.snapshot.node.name.isEmpty ? "Unnamed Mac" : remote.snapshot.node.name)
			Text(summary)
			if let power = remote.snapshot.power?.statusText() {
				Text(power)
			}
			if let load = remote.snapshot.load?.statusText() {
				Text(load)
			}
		}
	}

	private var summary: String {
		let phases = remote.snapshot.sessions.map { SessionPhase(rawValue: $0.phase) }
		let working = phases.filter { $0?.isWorking == true }.count
		let waiting = phases.filter { $0 == .waitingForYou }.count
		let sessions = remote.snapshot.sessions.count == 1 ? "1 session" : "\(remote.snapshot.sessions.count) sessions"
		return "\(sessions), \(working) working, \(waiting) \(waiting == 1 ? "needs" : "need") attention"
	}
}
