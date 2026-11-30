import SwiftUI
import QuadSessions

/// A stored session: title, last activity, and Live / Running badges.
struct SessionRow: View {
	let session: SessionSummary
	let isRunningHere: Bool

	var body: some View {
		VStack(alignment: .leading) {
			Text(session.displayTitle)
				.lineLimit(2)
			HStack {
				Text(session.modified, format: .relative(presentation: .named))
					.foregroundStyle(.secondary)
				if session.isReadOnly, !isRunningHere {
					SessionBadge(title: "Live", color: .green)
						.help("Running in another process — read only")
				}
				if isRunningHere {
					SessionBadge(title: "Running", color: .accentColor)
						.help("Running in QuadNode")
				}
			}
			.font(.caption)
		}
	}
}

/// A chat started in QuadNode.
struct RunningChatRow: View {
	let chat: ChatModel
	let workspace: Workspace

	var body: some View {
		HStack {
			Label(chat.title, systemImage: chat.fold.isTurnRunning ? "ellipsis.bubble.fill" : "bubble.left")
				.lineLimit(1)
			Spacer()
			if !chat.fold.pendingApprovals.isEmpty {
				SessionBadge(title: "\(chat.fold.pendingApprovals.count)", color: .orange)
					.help("Waiting for approval")
			}
			if chat.exitError != nil {
				SessionBadge(title: "Exited", color: .red)
					.help(chat.exitError ?? "")
				DismissChatButton(workspace: workspace, chat: chat)
					.labelStyle(.iconOnly)
					.buttonStyle(.borderless)
			}
		}
		.help(chat.workingDirectory?.path(percentEncoded: false) ?? "")
		.contextMenu {
			StopChatButton(workspace: workspace, chat: chat)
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
