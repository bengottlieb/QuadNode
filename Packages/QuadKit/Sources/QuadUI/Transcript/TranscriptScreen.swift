import SwiftUI
import QuadSessions

/// A stored session not running in QuadNode. Live sessions (owned by another process) are
/// read-only and update as their transcript grows, and can be continued in QuadNode too when idle; others can be resumed or forked.
public struct TranscriptScreen: View {
	let session: SessionSummary
	let workspace: Workspace
	@State private var model: TranscriptModel?

	public init(session: SessionSummary, workspace: Workspace) {
		self.session = session
		self.workspace = workspace
	}

	public var body: some View {
		VStack(spacing: 0) {
			if session.isReadOnly {
				ReadOnlyBanner(ownerPID: session.owner?.pid, desktopAppURL: workspace.desktopAppURL(for: session))
			}
			if let model, let error = model.error {
				ContentUnavailableView("Couldn't Read Transcript", systemImage: "exclamationmark.triangle", description: Text(error))
			} else if let model, !model.isLoading {
				ConversationView(items: model.fold.items)
			} else {
				ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
			}
			#if os(macOS)
				if let model, !model.isLoading {
					if session.isReadOnly {
						TakeOverBar(workspace: workspace, session: session)
					} else {
						ContinueBar(session: session, workspace: workspace)
					}
				}
			#endif
		}
		.navigationTitle(session.displayTitle)
		.navigationSubtitle(session.cwd.map(ToolDisplay.abbreviate) ?? "")
		.task(id: session.id) {
			let model = TranscriptModel(session: session, store: workspace.store)
			self.model = model
			await model.load()
		}
	}
}

#if os(macOS)
	/// Open in Desktop App / Resume Here / Fork buttons under a stored session's transcript.
	struct ContinueBar: View {
		let session: SessionSummary
		let workspace: Workspace

		var body: some View {
			HStack {
				Spacer()
				ShowInDesktopAppButton(url: workspace.desktopAppURL(for: session))
				Button("Fork", systemImage: "arrow.triangle.branch") {
					Task { await workspace.resume(session, fork: true) }
				}
				Button("Resume Here", systemImage: "play.fill") {
					Task { await workspace.resume(session, fork: false) }
				}
				.buttonStyle(.borderedProminent)
			}
			.disabled(!workspace.canContinue(session))
			.padding()
			.background(.bar)
		}
	}
#endif
