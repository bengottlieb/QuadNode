import Foundation
import QuadSessions
#if os(macOS)
	import QuadDriver

	extension Workspace {
		/// Starts a new session in a fresh git worktree `name` of `target`'s repository (the CLI's `--worktree`, run from
		/// `folder`) and selects it. The hosted session already names the worktree's folder, where the CLI runs it.
		public func startSession(in folder: URL, worktree name: String, target: WorktreeTarget) {
			let hosted = HostedSession(workingDirectory: target.folder(for: name))
			launch(hosted, CLIConfiguration.fromSettings(workingDirectory: folder, worktree: name))
		}
	}
#endif
