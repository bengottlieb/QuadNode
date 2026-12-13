import SwiftUI
import SharedSettings
import QuadModels

/// A session running in QuadNode: live transcript, the oldest pending approval (an AskUserQuestion request is answered
/// on its question card), and the composer.
public struct HostedSessionScreen: View {
	let model: HostedSession
	/// Shown with a Dismiss button after the agent exited with an error; nil hides it.
	let workspace: Workspace?
	@Setting(HidesTitleTagsSetting.self) private var hidesTitleTags

	public init(model: HostedSession, workspace: Workspace? = nil) {
		self.model = model
		self.workspace = workspace
	}

	public var body: some View {
		VStack(spacing: 0) {
			SessionTranscript(rows: model.fold.items, sessionId: model.sessionId, workspace: workspace, isRunning: model.fold.isTurnRunning)
				.environment(\.wrapUpResponder, model.wrapUpResponder)
			if let approval = model.fold.pendingApprovals.first {
				Group {
					if let ask = approval.request.askUserQuestion {
						AskUserQuestionApprovalCard(request: approval.request, ask: ask, queuedCount: model.fold.pendingApprovals.count - 1) { decision in
							model.respond(to: approval, with: decision)
						}
					} else {
						ApprovalCard(approval: approval, queuedCount: model.fold.pendingApprovals.count - 1) { decision in
							model.respond(to: approval, with: decision)
						}
					}
				}
				.id(approval.id)
				.padding(.horizontal)
			}
			if let workspace, model.fold.blockedPrompt?.isContinuedElsewhere == true {
				ContinuedElsewhereRow(workspace: workspace, hosted: model)
			} else if let others = workspace?.status(for: model).otherOwners.map(\.app), !others.isEmpty, model.isProcessRunning {
				AlsoOpenNote(others: others)
			}
			if let workspace, model.exitError != nil {
				ExitedBar(workspace: workspace, hosted: model)
			}
			if workspace == nil || model.exitError == nil || !model.draft.isEmpty {
				ComposerView(model: model, workspace: workspace)
			}
		}
		.navigationTitle(model.title.sessionTitle(hidingTags: hidesTitleTags))
		.sessionWindowSubtitle(model.workingDirectory.map { ToolDisplay.abbreviate($0.path(percentEncoded: false)) } ?? "", workspace: workspace, hosted: model)
	}
}

/// Replaces the composer once the agent has exited with an error.
struct ExitedBar: View {
	let workspace: Workspace
	let hosted: HostedSession

	var body: some View {
		HStack {
			Label("The agent exited.", systemImage: "exclamationmark.octagon")
				.foregroundStyle(.failure)
			Spacer()
			DismissSessionButton(workspace: workspace, hosted: hosted)
		}
		.padding()
		.background(.bar)
	}
}
