import Foundation
import QuadModels
import QuadSessions
#if os(macOS)
import QuadDriver
#endif

#if os(macOS)
	extension Workspace {
		/// Starts a new session in `folder` and selects it.
		public func startSession(in folder: URL) {
			let hosted = HostedSession(workingDirectory: folder)
			launch(hosted, CLIConfiguration.fromSettings(workingDirectory: folder))
		}

		/// Continues a stored session in QuadNode: in place (`fork == false`) or as a new forked session.
		/// Its transcript so far is shown above the new turns.
		public func resume(_ session: SessionSummary, fork: Bool) async {
			guard canContinue(session) else { return }
			await open(session, fork: fork)
		}

		/// Continues `session` in a new hosted session without checking who else has it open; `draft` prefills the composer.
		func open(_ session: SessionSummary, fork: Bool, draft: String = "") async {
			await repairStaleBranch(of: session)
			let entries = (try? await store.entries(for: session)) ?? []
			let history = await TranscriptFold.build(sessionId: session.id, entries: entries)
			let folder = URL(filePath: session.cwd ?? FileManager.default.homeDirectoryForCurrentUser.path(percentEncoded: false))
			let title = fork ? "Fork of \(session.displayTitle)" : session.displayTitle
			let hosted = HostedSession(workingDirectory: folder, title: title, resumedSessionId: fork ? nil : session.id, history: history)
			hosted.draft = draft
			// A fork gets its own name (the CLI records it as the transcript's custom-title), so the sidebar tells them apart.
			launch(hosted, CLIConfiguration.fromSettings(workingDirectory: folder, resumeSessionId: session.id, forkSession: fork, name: fork ? title : nil))
		}

		private func launch(_ hosted: HostedSession, _ configuration: CLIConfiguration) {
			add(hosted)
			Task { await hosted.run(CLIDriver(configuration: configuration)) }
		}
	}
#endif
