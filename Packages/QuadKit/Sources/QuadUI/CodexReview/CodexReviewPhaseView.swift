import SwiftUI
import QuadSessions

#if os(macOS)
	/// The sheet's body for where the review stands.
	struct CodexReviewPhaseView: View {
		let model: CodexReviewModel
		@ScaledMetric private var resultHeight = 420

		var body: some View {
			switch model.phase {
			case .reading:
				ProgressView("Reading the working copy…")
					.frame(maxWidth: .infinity)
			case .ready:
				if let scope = model.scope { CodexReviewOptions(model: model, scope: scope) }
			case .running(let since):
				CodexReviewProgress(target: model.target, since: since)
			case .done(let review):
				ScrollView {
					MarkdownView(text: review)
						.padding(.vertical)
				}
				.frame(height: resultHeight)
			case .failed(let error):
				CodexReviewFailure(error: error)
			}
		}
	}

	/// What to review, and an optional focus.
	struct CodexReviewOptions: View {
		@Bindable var model: CodexReviewModel
		let scope: CodexReviewScope

		var body: some View {
			Form {
				Picker("Review:", selection: $model.target) {
					ForEach(scope.targets, id: \.self) { target in
						Text(target.title).tag(target)
					}
				}
				.pickerStyle(.radioGroup)
				TextField("Focus:", text: $model.focus, prompt: Text("Optional: what Codex should look at especially"), axis: .vertical)
					.lineLimit(2...5)
			}
			if scope.isEmpty(model.target) {
				Label(CodexReviewError.nothingToReview.message, systemImage: "info.circle")
					.foregroundStyle(.secondary)
			}
		}
	}

	/// While Codex reviews: what, and for how long so far.
	struct CodexReviewProgress: View {
		let target: CodexReviewTarget
		let since: Date

		var body: some View {
			HStack(alignment: .firstTextBaseline) {
				ProgressView()
					.controlSize(.small)
				VStack(alignment: .leading) {
					Text("Codex is reviewing… \(Text(since, style: .timer))")
					Text(target.title)
						.foregroundStyle(.secondary)
					Text("A review usually takes a few minutes. Codex only reads the working copy.")
						.font(.callout)
						.foregroundStyle(.secondary)
				}
			}
			.frame(maxWidth: .infinity, alignment: .leading)
		}
	}

	/// Why there's no review, and the tail of Codex's log when there is one.
	struct CodexReviewFailure: View {
		let error: CodexReviewError
		@ScaledMetric private var logHeight = 160

		var body: some View {
			VStack(alignment: .leading) {
				Label(error.message, systemImage: "exclamationmark.triangle")
				if let log = error.log {
					ScrollView {
						Text(log)
							.font(.caption.monospaced())
							.textSelection(.enabled)
							.frame(maxWidth: .infinity, alignment: .leading)
					}
					.frame(height: logHeight)
				}
			}
		}
	}

	extension CodexReviewTarget {
		var title: String {
			switch self {
			case .uncommitted: "Uncommitted changes"
			case .branch(let base): "This branch against \(base)"
			}
		}
	}
#endif
