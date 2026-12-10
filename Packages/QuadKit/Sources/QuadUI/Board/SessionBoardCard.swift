import SwiftUI
import QuadSessions

/// A session on the board: its state symbol in a column of its own (`BoardCardSymbol`), and beside it the title and pin
/// (`BoardCardTitle`), the reason line and the meta line (`BoardCardCaptions`), for another Mac's session its Mac, and
/// tags (`BoardCardPlace`), and on a Needs You card whose approval QuadNode can answer, Deny and Allow. Click to open it; drag it into or out of Done.
struct SessionBoardCard: View {
	let session: SessionSummary
	let status: SessionBoardStatus
	let workspace: Workspace
	let onOpen: () -> Void
	@CornerRadius(.outer) private var cornerRadius

	var body: some View {
		let processStatus = workspace.status(for: session)
		HStack(alignment: .firstTextBaseline) {
			BoardCardSymbol(lane: status, status: processStatus)
			VStack(alignment: .leading) {
				BoardCardTitle(session: session, lane: status, workspace: workspace)
				BoardCardCaptions(session: session, lane: status, status: processStatus, workspace: workspace)
				BoardCardPlace(remote: session.remote, tags: workspace.metadata.tags(for: session.id).sorted())
				if status == .needsYou, let approval = workspace.boardApproval(for: session) {
					BoardCardApprovalButtons(approval: approval)
				}
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding()
		.cardSurface(emphasis: status == .needsYou ? .needsYou : nil)
		.contentShape(.rect(cornerRadius: cornerRadius))
		.onTapGesture(perform: open)
		#if os(macOS)
			.draggable(String.self, id: \.self, item: session.id)
		#else
			.draggable(session.id)
		#endif
		.contextMenu {
			UnresolvedMenuSection(session: session, workspace: workspace)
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
