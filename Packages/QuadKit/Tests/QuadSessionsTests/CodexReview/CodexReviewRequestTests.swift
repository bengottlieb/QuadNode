import Foundation
import Testing
@testable import QuadSessions

/// `codex exec review` arguments, the default target, the prompt handed to the session, and errors from Codex's exit.
@Suite struct CodexReviewRequestTests {
	let common = ["-m", "codex-auto-review", "-c", "sandbox_mode=\"read-only\"", "--ephemeral", "-o", "/tmp/out.md"]

	@Test func targetFlagsWithoutFocus() {
		#expect(CodexReviewRequest(target: .uncommitted).arguments(outputPath: "/tmp/out.md") == ["exec", "review", "--uncommitted"] + common)
		#expect(CodexReviewRequest(target: .branch(base: "main"), focus: "  \n").arguments(outputPath: "/tmp/out.md") == ["exec", "review", "--base", "main"] + common)
	}

	/// Codex refuses a target flag with instructions, so the focus carries the target, after `--` (a focus may start with "-").
	@Test func focusReplacesTheTargetFlag() throws {
		let uncommitted = CodexReviewRequest(target: .uncommitted, focus: " concurrency ").arguments(outputPath: "/tmp/out.md")
		#expect(Array(uncommitted.prefix(2 + common.count)) == ["exec", "review"] + common)
		#expect(uncommitted.dropLast().last == "--")
		let text = try #require(uncommitted.last)
		#expect(text.contains("staged, unstaged, and untracked"))
		#expect(text.hasSuffix("Focus on: concurrency"))

		let branch = CodexReviewRequest(target: .branch(base: "origin/main"), focus: "-tests").arguments(outputPath: "/tmp/out.md")
		#expect(!branch.contains("--base") && !branch.contains("--uncommitted"))
		let branchText = try #require(branch.last)
		#expect(branchText.contains("'origin/main'") && branchText.contains("git merge-base HEAD origin/main"))
		#expect(branchText.hasSuffix("Focus on: -tests"))
	}

	@Test func defaultTargetPrefersUncommittedChanges() {
		#expect(CodexReviewScope(branch: "feature", hasUncommitted: true, base: "main", commitsAhead: 3).defaultTarget == .uncommitted)
		#expect(CodexReviewScope(branch: "feature", hasUncommitted: false, base: "main", commitsAhead: 3).defaultTarget == .branch(base: "main"))
		#expect(CodexReviewScope(branch: "feature", hasUncommitted: false, base: "main", commitsAhead: 0).defaultTarget == .uncommitted)
		#expect(CodexReviewScope(branch: "main", hasUncommitted: false, base: nil).defaultTarget == .uncommitted)
	}

	@Test func targetsAndEmptiness() {
		let clean = CodexReviewScope(branch: "feature", hasUncommitted: false, base: "main", commitsAhead: 0)
		#expect(clean.targets == [.uncommitted, .branch(base: "main")])
		#expect(clean.isEmpty(.uncommitted) && clean.isEmpty(.branch(base: "main")))
		let ahead = CodexReviewScope(branch: "feature", hasUncommitted: false, base: "main", commitsAhead: 1)
		#expect(ahead.isEmpty(.uncommitted) && !ahead.isEmpty(.branch(base: "main")))
		let dirty = CodexReviewScope(branch: "main", hasUncommitted: true, base: nil)
		#expect(dirty.targets == [.uncommitted])
		#expect(!dirty.isEmpty(.uncommitted) && !dirty.isEmpty(.branch(base: "main")))
	}

	@Test func sessionPromptStartsWithThePrefixLine() {
		let prompt = CodexReviewPrompt.prompt(for: "\n- [P1] Off by one in `count`\n")
		#expect(prompt == "Codex reviewed these changes. Check each finding against the code and fix the ones that hold up:\n\n- [P1] Off by one in `count`")
	}

	@Test func errorsFromExitStatus() {
		#expect(CodexReviewError(exitStatus: 127, log: "env: node: No such file or directory") == .notInstalled)
		#expect(CodexReviewError(exitStatus: 1, log: "Error: Not logged in. Run codex login") == .notSignedIn(log: "Error: Not logged in. Run codex login"))
		#expect(CodexReviewError(exitStatus: 1, log: "unexpected status 401 Unauthorized") == .notSignedIn(log: "unexpected status 401 Unauthorized"))
		#expect(CodexReviewError(exitStatus: 1, log: "The model `codex-auto-review` does not exist") == .modelUnavailable(log: "The model `codex-auto-review` does not exist"))
		#expect(CodexReviewError(exitStatus: 2, log: "boom") == .failed(status: 2, log: "boom"))
		#expect(CodexReviewError.notInstalled.log == nil)
	}

	@Test func logTailKeepsTheLastNonEmptyLines() {
		let log = (1...30).map { "line \($0)" }.joined(separator: "\n\n") + "\n"
		let tail = CodexReviewError.tail(of: log).split(separator: "\n")
		#expect(tail.count == CodexReviewError.logLines)
		#expect(tail.first == "line 11" && tail.last == "line 30")
	}

	@Test func environmentDropsAgentVariables() {
		let base = ["CLAUDE_CODE_ENTRYPOINT": "cli", "ANTHROPIC_API_KEY": "x", "CLAUDECODE": "1", "HOME": "/Users/me", "PATH": "/usr/bin"]
		let environment = CodexReviewRunner.environment(for: URL(filePath: "/opt/node/bin/codex"), base: base)
		#expect(environment == ["HOME": "/Users/me", "PATH": "/opt/node/bin:/usr/bin"])
	}
}
