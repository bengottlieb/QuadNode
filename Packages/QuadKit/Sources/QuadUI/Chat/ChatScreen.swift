import SwiftUI
import QuadModels

/// A session running in QuadNode: live transcript, the oldest pending approval, and the composer.
public struct ChatScreen: View {
	let model: ChatModel
	/// Shown with a Dismiss button after the agent exited with an error; nil hides it.
	let workspace: Workspace?

	public init(model: ChatModel, workspace: Workspace? = nil) {
		self.model = model
		self.workspace = workspace
	}

	public var body: some View {
		VStack(spacing: 0) {
			ConversationView(items: model.fold.items)
			if let approval = model.fold.pendingApprovals.first {
				ApprovalCard(approval: approval, queuedCount: model.fold.pendingApprovals.count - 1) { decision in
					model.respond(to: approval, with: decision)
				}
				.padding(.horizontal)
			}
			if let workspace, model.fold.blockedPrompt?.isContinuedElsewhere == true {
				ContinuedElsewhereRow(workspace: workspace, chat: model)
			} else if let others = workspace?.status(for: model).otherOwners.map(\.app), !others.isEmpty, model.isProcessRunning {
				AlsoOpenNote(others: others)
			}
			if let workspace, model.exitError != nil {
				ExitedBar(workspace: workspace, chat: model)
			} else {
				ComposerView(model: model)
			}
		}
		.navigationTitle(model.title)
		.navigationSubtitle(model.workingDirectory.map { ToolDisplay.abbreviate($0.path(percentEncoded: false)) } ?? "")
	}
}

/// Replaces the composer once the agent has exited with an error.
struct ExitedBar: View {
	let workspace: Workspace
	let chat: ChatModel

	var body: some View {
		HStack {
			Label("The agent exited.", systemImage: "exclamationmark.octagon")
				.foregroundStyle(.red)
			Spacer()
			DismissChatButton(workspace: workspace, chat: chat)
		}
		.padding()
		.background(.bar)
	}
}
