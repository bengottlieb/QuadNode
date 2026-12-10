import SwiftUI
import SharedSettings
import QuadSessions

/// A hosted session started in QuadNode, with a stored row's two-line anatomy: the state symbol of its phase's lane (a
/// spinner while it works, the crashed symbol once it exited with a problem), the title (one line, truncated), then one caption line: "Exited"
/// in `.failure` with the dismiss button, else why it needs you or what it's doing with the lane timer, else its folder,
/// then its desktop app profiles. The full title, then its folder's path, is the row's tooltip.
struct HostedSessionRow: View {
	let hosted: HostedSession
	let workspace: Workspace
	@Setting(HidesTitleTagsSetting.self) private var hidesTitleTags

	var body: some View {
		let status = workspace.status(for: hosted)
		let lane = SessionBoardStatus(phase: status.phase)
		HStack(alignment: .firstTextBaseline) {
			PhaseBadge(style: hosted.exitError == nil ? SessionStateStyle(row: lane, status: status) : .crashed, status: status, lane: lane)
			VStack(alignment: .leading) {
				Text(hosted.title.sessionTitle(hidingTags: hidesTitleTags))
					.lineLimit(2)
				HostedSessionCaption(hosted: hosted, workspace: workspace, status: status, lane: lane)
			}
		}
		.help(tooltip)
		.contextMenu {
			StopSessionButton(workspace: workspace, hosted: hosted)
			CopySessionTitleButton(title: hosted.title)
		}
	}

	/// The full shown title, then a blank line and its folder's path, when it has one.
	private var tooltip: String {
		let title = hosted.title.sessionTitle(hidingTags: hidesTitleTags)
		guard let folder = hosted.workingDirectory?.path(percentEncoded: false) else { return title }
		return title + "\n\n" + folder
	}
}

/// A hosted row's second line.
struct HostedSessionCaption: View {
	let hosted: HostedSession
	let workspace: Workspace
	let status: SessionProcessStatus
	let lane: SessionBoardStatus

	var body: some View {
		let reason = hosted.fold.attentionReason
		HStack {
			if let exitError = hosted.exitError {
				Text("Exited")
					.foregroundStyle(.failure)
					.help(exitError)
				DismissSessionButton(workspace: workspace, hosted: hosted)
					.labelStyle(.iconOnly)
					.buttonStyle(.borderless)
			} else if StatusText.rowCaption(status, lane: lane, reason: reason, now: .now) != nil {
				SessionLiveCaption(status: status, lane: lane, reason: reason)
			} else if let folder = hosted.workingDirectory?.lastPathComponent {
				Text(folder)
					.truncationMode(.middle)
			}
			DesktopAppBadges(labels: workspace.desktopAppLabels(cliSessionId: hosted.sessionId))
		}
		.font(.caption)
		.foregroundStyle(.secondary)
		.lineLimit(1)
	}
}
