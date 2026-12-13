import SwiftUI
import SharedSettings
import QuadLink
import QuadSessions

/// A session on another Mac: its transcript in the usual transcript views and modes, followed from that Mac while it's
/// open here (`TranscriptModel` reading this Mac's mirror), under a line saying where it stands; while live, the
/// controls that Mac allows below it (`RemoteControlBar`). With no copy here and that Mac out of reach, the status form
/// says the transcript loads once that Mac can be reached.
struct RemoteTranscriptScreen: View {
	let session: SessionSummary
	let remote: RemoteSession
	let workspace: Workspace
	@State private var model: TranscriptModel?
	@Setting(HidesTitleTagsSetting.self) private var hidesTitleTags

	var body: some View {
		RemoteTranscriptContent(model: model, session: session, remote: remote, workspace: workspace)
			.navigationTitle(session.displayTitle.sessionTitle(hidingTags: hidesTitleTags))
			.sessionWindowSubtitle(remote.nodeName, workspace: workspace, session: session)
			.task(id: session.id) {
				let model = TranscriptModel(session: session, store: workspace.store, nodeLink: workspace.nodeLink)
				self.model = model
				await model.load()
			}
	}
}

/// The transcript with its banner, a loading or not-available message, or the status form (`remoteDisplay`).
private struct RemoteTranscriptContent: View {
	let model: TranscriptModel?
	let session: SessionSummary
	let remote: RemoteSession
	let workspace: Workspace

	var body: some View {
		if let model, model.error != nil {
			RemoteSessionScreen(session: session, remote: remote, workspace: workspace)
		} else if let model, !model.isLoading {
			switch model.remoteDisplay {
			case .noCopy:
				RemoteSessionScreen(session: session, remote: remote, workspace: workspace, note: "The transcript will load when \(remote.nodeName) can be reached, on this network or through iCloud.")
			case .loading(hasCopy: false):
				ProgressView("Loading the transcript from \(remote.nodeName)…")
					.frame(maxWidth: .infinity, maxHeight: .infinity)
			case .unavailable(hasCopy: false):
				ContentUnavailableView("Transcript Not Available", systemImage: "doc.text", description: Text("\(remote.nodeName) doesn't share this session's transcript."))
			default:
				VStack(spacing: 0) {
					RemoteTranscriptBanner(display: model.remoteDisplay, nodeName: remote.nodeName, isControllable: isControllable, isThroughICloud: model.followState?.isThroughICloud == true, move: move) {
						if let move { workspace.nodeLink?.cancelMove(move.moveID) }
					}
					SessionTranscript(rows: model.fold.items, sessionId: session.id, workspace: workspace)
						.environment(\.wrapUpResponder, model.remoteDisplay == .live ? WrapUpResponder(nodeLink: workspace.nodeLink, remote: remote) : nil)
						.environment(\.questionRoute, { NextPromptRoute.question(nodeLink: workspace.nodeLink, remote: remote, answering: $0) })
					if model.remoteDisplay == .live, let nodeLink = workspace.nodeLink {
						RemoteControlBar(nodeLink: nodeLink, remote: remote, workspace: workspace, title: session.displayTitle)
					}
				}
			}
		} else {
			ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
		}
	}

	private var move: IncomingMove? {
		workspace.nodeLink?.shownMove(for: TranscriptFollowKey(nodeID: remote.node.id, sessionID: remote.session.id))
	}

	private var isControllable: Bool {
		workspace.nodeLink?.liveStates[TranscriptFollowKey(nodeID: remote.node.id, sessionID: remote.session.id)]?.canControl == true
	}
}
