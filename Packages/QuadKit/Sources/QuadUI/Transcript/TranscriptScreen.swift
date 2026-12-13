import SwiftUI
import SharedSettings
import QuadSessions

/// A stored session not running in QuadNode. Live sessions (owned by another process) are
/// read-only and update as their transcript grows, and can be continued in QuadNode too when idle; others can be resumed or forked.
public struct TranscriptScreen: View {
	let session: SessionSummary
	let workspace: Workspace
	@State private var model: TranscriptModel?
	@Setting(HidesTitleTagsSetting.self) private var hidesTitleTags

	public init(session: SessionSummary, workspace: Workspace) {
		self.session = session
		self.workspace = workspace
	}

	public var body: some View {
		VStack(spacing: 0) {
			if session.provider == .codex {
				Label { Text("Read-only history") } icon: { ProviderIcon(session: session) }
					.font(.callout)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity)
					.padding(.vertical)
					.background(.bar)
			} else if session.owner != nil {
				ReadOnlyBanner(ownerPID: session.owner?.pid)
			}
			if let model, let error = model.error {
				ContentUnavailableView {
					Label("Couldn't Read Transcript", systemImage: "exclamationmark.triangle")
				} description: {
					Text(error)
				} actions: {
					if session.provider == .codex {
						Button("Try Again") { Task { await model.load() } }
					}
				}
			} else if let model, !model.isLoading {
				SessionTranscript(rows: model.fold.items, sessionId: session.id, workspace: workspace)
					#if os(macOS)
						.environment(\.wrapUpResponder, workspace.wrapUpResponder(for: session))
						.environment(\.questionRoute, { workspace.questionRoute(for: session, answering: $0) })
					#endif
			} else {
				ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
			}
			#if os(macOS)
				if session.provider == .claude, let model, !model.isLoading {
					if let away = workspace.givenUp(session) {
						MovedAwayBar(workspace: workspace, session: session, away: away)
					} else if session.owner != nil {
						TakeOverBar(workspace: workspace, session: session)
					} else {
						ContinueBar(session: session, workspace: workspace)
					}
				}
			#endif
		}
		.navigationTitle(session.displayTitle.sessionTitle(hidingTags: hidesTitleTags))
		.sessionWindowSubtitle(session.cwd.map(ToolDisplay.abbreviate) ?? "", workspace: workspace, session: session)
		.task(id: HistoryRevision(id: session.id, modified: session.provider == .codex ? session.modified : nil)) {
			let model = TranscriptModel(session: session, store: workspace.store, codexHistory: workspace.codexHistory)
			self.model = model
			await model.load()
		}
	}
}

/// Changes to the remote listing reload its snapshot. File-backed live sessions update through their tail.
private struct HistoryRevision: Equatable {
	let id: String
	let modified: Date?
}

#if os(macOS)
	/// Open in Desktop App / Resume Here / Fork buttons under a stored session's transcript.
	struct ContinueBar: View {
		let session: SessionSummary
		let workspace: Workspace

		var body: some View {
			HStack {
				Spacer()
				ShowInDesktopAppButton(workspace: workspace, session: session)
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
