import SwiftUI
import SharedSettings
import QuadSessions

/// A session on the board: title, why it needs you, its phase and current activity, project and branch, age, cost, the
/// Mac it's on (for another Mac's) and tags.
/// Click to open it; drag it into or out of Done.
struct SessionBoardCard: View {
	let session: SessionSummary
	let status: SessionBoardStatus
	let workspace: Workspace
	let onOpen: () -> Void
	@ScaledMetric private var cornerRadius = 8
	@Setting(HidesTitleTagsSetting.self) private var hidesTitleTags

	var body: some View {
		VStack(alignment: .leading) {
			HStack(alignment: .firstTextBaseline) {
				Text(session.displayTitle.sessionTitle(hidingTags: hidesTitleTags))
					.font(.headline)
					.lineLimit(2)
					.foregroundStyle(session.remote?.isConnected == false ? .secondary : .primary)
				Spacer(minLength: 0)
				UnresolvedMark(resolution: workspace.resolution(for: session))
				if workspace.metadata.metadata(for: session.id).isPinned {
					Image(systemName: "pin.fill")
						.foregroundStyle(.secondary)
						.help("Pinned")
				}
			}
			if status == .needsYou, let reason = workspace.attentionReason(for: session) {
				Label(reason, systemImage: "exclamationmark.circle")
					.font(.callout)
					.foregroundStyle(.orange)
					.lineLimit(2)
			}
			BoardCardStatus(status: workspace.status(for: session), lane: status, showsActivity: status != .needsYou || workspace.attentionReason(for: session) == nil)
			BoardCardLocation(project: workspace.project(for: session).displayName, branch: session.gitBranch, changes: workspace.pendingChanges(for: session))
			BoardCardFooter(agent: session.agentName, modified: session.modified, cost: session.costUSD)
			if let remote = session.remote {
				BoardCardNode(remote: remote)
			}
			BoardCardTags(tags: workspace.metadata.tags(for: session.id).sorted())
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding()
		.background(.background, in: .rect(cornerRadius: cornerRadius))
		.overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(.separator))
		.contentShape(.rect(cornerRadius: cornerRadius))
		.onTapGesture(perform: open)
		#if os(macOS)
			.draggable(String.self, id: \.self, item: session.id)
		#else
			.draggable(session.id)
		#endif
		.contextMenu {
			BoardCardMenu(session: session, workspace: workspace, open: open)
			ShowInDesktopAppButton(workspace: workspace, session: session)
		}
		.help([workspace.resolution(for: session).explanation, session.cwd].compactMap { $0 }.joined(separator: "\n\n"))
	}

	private func open() {
		workspace.select(session)
		onOpen()
	}
}

/// Open, Mark Done / Not Done, Pin / Unpin, Hide / Unhide.
struct BoardCardMenu: View {
	let session: SessionSummary
	let workspace: Workspace
	let open: () -> Void

	var body: some View {
		let metadata = workspace.metadata
		let info = metadata.metadata(for: session.id)
		Button("Open", systemImage: "arrow.up.forward.app", action: open)
		Button(info.isDone ? "Mark Not Done" : "Mark Done", systemImage: info.isDone ? "circle" : "checkmark.circle") {
			metadata.toggleDone(session.id)
		}
		Button(info.isPinned ? "Unpin" : "Pin", systemImage: info.isPinned ? "pin.slash" : "pin") {
			metadata.togglePin(session.id)
		}
		Button(info.isHidden ? "Unhide" : "Hide", systemImage: info.isHidden ? "eye" : "eye.slash") {
			workspace.toggleHidden(session)
		}
	}
}
