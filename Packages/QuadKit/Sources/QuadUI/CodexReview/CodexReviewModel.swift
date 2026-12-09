import Foundation
import Observation
import QuadSessions

#if os(macOS)
	/// The session a Codex review is for: its title, the folder Codex runs in, and where Send to Session goes (the stored
	/// session's id, the hosted session's id, or both).
	struct CodexReviewSubject: Hashable {
		let title: String
		let folder: String
		let sessionID: String?
		let hostedID: UUID?
	}

	/// One Review with Codex sheet: reads the working copy, then runs one review at a time off the main actor
	/// (`CodexReviewRunner`). Closing the sheet cancels a running review (`cancel()`), which terminates Codex.
	@MainActor @Observable final class CodexReviewModel: Identifiable {
		enum Phase: Equatable {
			case reading
			case ready
			case running(since: Date)
			case done(String)
			case failed(CodexReviewError)
		}

		let id = UUID()
		let subject: CodexReviewSubject
		private(set) var phase = Phase.reading
		private(set) var scope: CodexReviewScope?
		var target = CodexReviewTarget.uncommitted
		var focus = ""
		@ObservationIgnored private var task: Task<Void, Never>?

		init(subject: CodexReviewSubject) {
			self.subject = subject
		}

		/// Reads the working copy once and picks the default target (`CodexReviewScope.defaultTarget`).
		func load() async {
			guard scope == nil else { return }
			phase = .reading
			let folder = subject.folder
			switch await BlockingIO.run({ CodexReviewScope.read(at: folder) }) {
			case .success(let scope):
				self.scope = scope
				target = scope.defaultTarget
				phase = .ready
			case .failure(let error):
				phase = .failed(error)
			}
		}

		var canStart: Bool {
			guard phase == .ready, let scope else { return false }
			return !scope.isEmpty(target)
		}

		func start() {
			guard canStart else { return }
			let request = CodexReviewRequest(target: target, focus: focus)
			let folder = subject.folder
			phase = .running(since: .now)
			task = Task {
				do {
					let review = try await CodexReviewRunner.run(request, in: folder)
					phase = .done(review)
				} catch is CancellationError {
					return
				} catch let error as CodexReviewError {
					phase = .failed(error)
				} catch {
					phase = .failed(.failed(status: -1, log: error.localizedDescription))
				}
			}
		}

		/// Back to the target and focus after a failure (or reads the working copy again if that's what failed).
		func tryAgain() async {
			if scope == nil { await load() } else { phase = .ready }
		}

		/// Terminates a running review.
		func cancel() {
			task?.cancel()
			task = nil
		}
	}
#endif
