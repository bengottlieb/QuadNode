import SwiftUI
import SharedSettings

/// A hosted session started in QuadNode.
struct HostedSessionRow: View {
	let hosted: HostedSession
	let workspace: Workspace
	@Setting(HidesTitleTagsSetting.self) private var hidesTitleTags

	var body: some View {
		HStack {
			Label(hosted.title.sessionTitle(hidingTags: hidesTitleTags), systemImage: hosted.fold.isTurnRunning ? "ellipsis.bubble.fill" : "bubble.left")
				.lineLimit(1)
			Spacer()
			DesktopAppBadges(labels: workspace.desktopAppLabels(cliSessionId: hosted.sessionId))
			if hosted.exitError != nil {
				SessionBadge(title: "Exited", color: .red)
					.help(hosted.exitError ?? "")
				DismissSessionButton(workspace: workspace, hosted: hosted)
					.labelStyle(.iconOnly)
					.buttonStyle(.borderless)
			} else {
				PhaseIndicator(status: workspace.status(for: hosted))
					.font(.caption)
			}
		}
		.help(hosted.workingDirectory?.path(percentEncoded: false) ?? "")
		.contextMenu {
			StopSessionButton(workspace: workspace, hosted: hosted)
			CopySessionTitleButton(title: hosted.title)
		}
	}
}

struct SessionBadge: View {
	let title: String
	let color: Color
	@ScaledMetric private var inset = 6

	var body: some View {
		Text(title)
			.font(.caption2.weight(.semibold))
			.foregroundStyle(color)
			.padding(.horizontal, inset)
			.background(color.opacity(0.15), in: .capsule)
	}
}
