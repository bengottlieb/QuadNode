import Foundation

/// Why a Codex review didn't produce a review. Failures of Codex itself carry the tail of its log.
public enum CodexReviewError: Error, Hashable, Sendable {
	case notInstalled
	case notARepository
	case nothingToReview
	case notSignedIn(log: String)
	case modelUnavailable(log: String)
	case failed(status: Int32, log: String)
	/// Codex exited cleanly but wrote no review.
	case noReview(log: String)

	/// How many trailing lines of Codex's log an error keeps.
	public static let logLines = 20

	/// A non-zero exit, by status and what the log says: 126/127 is a missing interpreter or binary (an npm install
	/// without `node`), sign-in and model problems by their wording, anything else plainly failed.
	public init(exitStatus: Int32, log: String) {
		let tail = Self.tail(of: log)
		let lowered = log.lowercased()
		if exitStatus == 126 || exitStatus == 127 {
			self = .notInstalled
		} else if ["not logged in", "codex login", "please log in", "unauthorized"].contains(where: lowered.contains) {
			self = .notSignedIn(log: tail)
		} else if lowered.contains("model"), ["not found", "does not exist", "not supported", "unknown model", "not available", "model_not_found"].contains(where: lowered.contains) {
			self = .modelUnavailable(log: tail)
		} else {
			self = .failed(status: exitStatus, log: tail)
		}
	}

	/// The last `logLines` non-empty lines.
	public static func tail(of log: String) -> String {
		log.split(whereSeparator: \.isNewline).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.suffix(logLines).joined(separator: "\n")
	}

	/// One plain sentence for the sheet.
	public var message: String {
		switch self {
		case .notInstalled: "Codex isn't installed on this Mac. Install the codex CLI, then try again."
		case .notARepository: "This session's folder isn't a git working copy."
		case .nothingToReview: "There's nothing to review: no changes for this target."
		case .notSignedIn: "Codex isn't signed in. Run `codex login` in Terminal, then try again."
		case .modelUnavailable: "Codex can't use the \(CodexReviewRequest.model) model with this account."
		case .failed(let status, _): "Codex stopped with an error (exit status \(status))."
		case .noReview: "Codex finished without writing a review."
		}
	}

	/// The tail of Codex's log, when there is one.
	public var log: String? {
		switch self {
		case .notSignedIn(let log), .modelUnavailable(let log), .failed(_, let log), .noReview(let log): log.isEmpty ? nil : log
		case .notInstalled, .notARepository, .nothingToReview: nil
		}
	}
}
