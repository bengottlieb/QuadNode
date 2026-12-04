import SwiftUI
import QuadLink
import QuadModels
import QuadSessions
import SharedSettings

/// The "Share with my other Macs" toggle, the link's status, and the other Macs it knows. The list only lets the link be
/// checked by eye; remote sessions get their real place in the sidebar later.
struct NodeSharingSettingsSection: View {
	let nodeLink: NodeLink
	@Setting(ShareWithOtherMacsSetting.self) private var isSharing

	var body: some View {
		Section {
			Toggle("Share with my other Macs", isOn: $isSharing)
			LabeledContent("Status") {
				Text(nodeLink.state.statusText)
					.foregroundStyle(isUnavailable ? .red : .secondary)
			}
			ForEach(nodeLink.sortedRemoteNodes) { remote in
				RemoteNodeRow(remote: remote)
			}
		} header: {
			Text("Other Macs")
		} footer: {
			Text("Shows the sessions running on your other Macs that are signed in to the same iCloud account and on the same local network, and shows them yours.")
				.foregroundStyle(.secondary)
		}
		.onChange(of: isSharing) { nodeLink.applySharingSetting() }
	}

	private var isUnavailable: Bool {
		if case .unavailable = nodeLink.state { true } else { false }
	}
}

/// One other Mac: its name, how many sessions it has and how many are working or need attention, and whether it's
/// connected now or when it was last heard from.
struct RemoteNodeRow: View {
	let remote: RemoteNode

	var body: some View {
		LabeledContent {
			if remote.isConnected {
				Text("Nearby")
			} else {
				Text("Last seen \(Text(remote.receivedAt, style: .relative)) ago")
			}
		} label: {
			Text(remote.snapshot.node.name.isEmpty ? "Unnamed Mac" : remote.snapshot.node.name)
			Text(summary)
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
