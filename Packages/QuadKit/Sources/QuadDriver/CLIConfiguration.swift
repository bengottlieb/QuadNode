import Foundation

#if os(macOS)
	/// How to launch one claude CLI process in stream-json mode.
	public struct CLIConfiguration: Sendable, Hashable {
		/// The `claude` executable. Nil means locate it (`~/.local/bin`, Homebrew, `/usr/local/bin`, then the login shell's PATH).
		public var executableURL: URL?
		/// The session's cwd; the process runs here.
		public var workingDirectory: URL
		/// `--model` alias or id (e.g. `haiku`); nil uses the CLI default.
		public var model: String?
		/// `--resume <id>`.
		public var resumeSessionId: String?
		/// `--fork-session` (only meaningful with `resumeSessionId`).
		public var forkSession: Bool
		/// `--permission-mode` (`default`, `acceptEdits`, `plan`, `auto`, ...). Nil (the default) passes no flag, so the
		/// CLI applies the user's own settings (`permissions.defaultMode` and the allow/deny rules); see `permissionMode(setting:recorded:)`.
		public var permissionMode: String?
		/// `--name`: the session's display name; the CLI writes it as the transcript's `custom-title`.
		public var name: String?
		/// `--worktree <name>`: the CLI creates a git worktree `<main repository>/.claude/worktrees/<name>` (a `/` becomes
		/// `+`) on branch `worktree-<name>` and runs the session there (see `WorktreeName`).
		public var worktree: String?
		public var extraArguments: [String]
		/// Applied last to the child environment, after `ANTHROPIC_*`/`CLAUDE_CODE_*` are stripped
		/// (e.g. to opt back into an `ANTHROPIC_API_KEY`).
		public var environmentOverrides: [String: String]

		public init(workingDirectory: URL, executableURL: URL? = nil, model: String? = nil, resumeSessionId: String? = nil, forkSession: Bool = false, permissionMode: String? = nil, name: String? = nil, worktree: String? = nil, extraArguments: [String] = [], environmentOverrides: [String: String] = [:]) {
			self.workingDirectory = workingDirectory
			self.executableURL = executableURL
			self.model = model
			self.resumeSessionId = resumeSessionId
			self.forkSession = forkSession
			self.permissionMode = permissionMode
			self.name = name
			self.worktree = worktree
			self.extraArguments = extraArguments
			self.environmentOverrides = environmentOverrides
		}

		/// Full argument list (excluding the executable).
		public var arguments: [String] {
			var arguments = ["-p", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose", "--include-partial-messages", "--permission-prompt-tool", "stdio"]
			if let model { arguments += ["--model", model] }
			if let resumeSessionId {
				arguments += ["--resume", resumeSessionId]
				if forkSession { arguments.append("--fork-session") }
			}
			if let permissionMode { arguments += ["--permission-mode", permissionMode] }
			if let name { arguments += ["--name", name] }
			if let worktree { arguments += ["--worktree", worktree] }
			return arguments + extraArguments
		}
	}
#endif
