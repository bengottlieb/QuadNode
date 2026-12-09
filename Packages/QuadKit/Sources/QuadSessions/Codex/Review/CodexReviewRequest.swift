import Foundation

/// What Codex's reviewer looks at: the working copy's uncommitted changes, or the branch against its base.
public enum CodexReviewTarget: Hashable, Sendable {
	case uncommitted
	case branch(base: String)
}

/// One `codex exec review` run: the target, an optional focus, read-only and ephemeral, the final review written to a file.
public struct CodexReviewRequest: Hashable, Sendable {
	public static let model = "codex-auto-review"

	public var target: CodexReviewTarget
	/// Extra instructions; blank means none.
	public var focus: String

	public init(target: CodexReviewTarget, focus: String = "") {
		self.target = target
		self.focus = focus
	}

	/// The arguments after `codex`. Codex refuses a target flag (`--uncommitted`, `--base`) together with custom
	/// instructions, so with a focus the target goes into the instructions instead (`instructions`).
	public func arguments(outputPath: String) -> [String] {
		var arguments = ["exec", "review"]
		if instructions == nil { arguments += targetFlags }
		arguments += ["-m", Self.model, "-c", "sandbox_mode=\"read-only\"", "--ephemeral", "-o", outputPath]
		if let instructions { arguments += ["--", instructions] }
		return arguments
	}

	var targetFlags: [String] {
		switch target {
		case .uncommitted: ["--uncommitted"]
		case .branch(let base): ["--base", base]
		}
	}

	/// With a focus: the target in the words of Codex's own presets, then the focus. Nil without one.
	var instructions: String? {
		let focus = focus.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !focus.isEmpty else { return nil }
		let scope = switch target {
		case .uncommitted:
			"Review the current code changes (staged, unstaged, and untracked files) and provide prioritized findings."
		case .branch(let base):
			"Review the code changes against the base branch '\(base)': find the merge base with `git merge-base HEAD \(base)`, then run `git diff` against it to see the changes. Provide prioritized findings."
		}
		return scope + "\n\nFocus on: " + focus
	}
}

/// Handing a finished review to the session it reviewed.
public enum CodexReviewPrompt {
	public static let prefix = "Codex reviewed these changes. Check each finding against the code and fix the ones that hold up:"

	/// The prefix line, a blank line, then the review.
	public static func prompt(for review: String) -> String {
		prefix + "\n\n" + review.trimmingCharacters(in: .whitespacesAndNewlines)
	}
}
