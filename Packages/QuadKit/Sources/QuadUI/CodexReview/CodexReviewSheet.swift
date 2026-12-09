import SwiftUI
import QuadSessions

#if os(macOS)
	/// Presents `CodexReviewSheet` for `workspace.codexReview` (Review with Codex…).
	struct CodexReviewSheets: ViewModifier {
		@Bindable var workspace: Workspace

		func body(content: Content) -> some View {
			content.sheet(item: $workspace.codexReview) { model in
				CodexReviewSheet(workspace: workspace, model: model)
			}
		}
	}

	/// Review with Codex: target and focus, then Codex's review of the session's working copy, to copy or send to the
	/// session as its next prompt. Closing the sheet (Cancel, Done, Escape) cancels a review still running.
	struct CodexReviewSheet: View {
		let workspace: Workspace
		let model: CodexReviewModel
		@ScaledMetric private var width = 600

		var body: some View {
			VStack(alignment: .leading) {
				VStack(alignment: .leading) {
					Text("Review with Codex")
						.font(.headline)
					Text(model.subject.title)
						.foregroundStyle(.secondary)
						.lineLimit(2)
				}
				Divider()
				CodexReviewPhaseView(model: model)
				CodexReviewButtons(workspace: workspace, model: model)
			}
			.padding()
			.frame(width: width)
			.fixedSize(horizontal: false, vertical: true)
			.task { await model.load() }
			.onDisappear { model.cancel() }
		}
	}

	/// The bottom row: Cancel (Done once there's a result) and the phase's actions.
	struct CodexReviewButtons: View {
		let workspace: Workspace
		let model: CodexReviewModel
		@Environment(\.dismiss) private var dismiss

		var body: some View {
			HStack {
				if case .done(let review) = model.phase {
					CodexReviewSendCaption(sender: workspace.nextPromptSender(for: model.subject))
					Spacer()
					Button("Copy", systemImage: "doc.on.doc") {
						NSPasteboard.general.clearContents()
						NSPasteboard.general.setString(review, forType: .string)
					}
					Button("Done", role: .cancel) { dismiss() }
						.keyboardShortcut(.cancelAction)
					CodexReviewSendButton(sender: workspace.nextPromptSender(for: model.subject), review: review) { dismiss() }
				} else {
					Spacer()
					Button("Cancel", role: .cancel) { dismiss() }
						.keyboardShortcut(.cancelAction)
					if case .failed = model.phase {
						Button("Try Again") { Task { await model.tryAgain() } }
							.keyboardShortcut(.defaultAction)
					} else {
						Button("Review") { model.start() }
							.keyboardShortcut(.defaultAction)
							.disabled(!model.canStart)
					}
				}
			}
		}
	}

	/// Send to Session: the review, after one line saying what to do with it, as the session's next prompt; off while the
	/// session can't take one (`WrapUpResponder.isEnabled`).
	struct CodexReviewSendButton: View {
		let sender: WrapUpResponder?
		let review: String
		let sent: () -> Void

		var body: some View {
			Button("Send to Session", systemImage: "paperplane") {
				guard let sender, sender.isEnabled else { return }
				_ = sender.send(CodexReviewPrompt.prompt(for: review))
				sent()
			}
			.keyboardShortcut(.defaultAction)
			.disabled(!(sender?.isEnabled ?? false))
		}
	}

	/// Why Send to Session is off, or that sending continues the session in QuadNode.
	struct CodexReviewSendCaption: View {
		let sender: WrapUpResponder?

		var body: some View {
			if let sender, sender.isEnabled, sender.caption != nil {
				Text("Sending continues this session in QuadNode.")
					.font(.caption)
					.foregroundStyle(.secondary)
			} else if !(sender?.isEnabled ?? false) {
				Text("The session can't take a prompt right now.")
					.font(.caption)
					.foregroundStyle(.secondary)
			}
		}
	}
#endif
