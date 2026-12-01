import Foundation
import QuadSessions
#if os(macOS)
import QuadDriver
import QuadGuardCore
#endif

#if os(macOS)
	/// Recovering a hosted session whose prompt the session guard refused (another app continued the session).
	extension Workspace {
		/// Stops the hosted session's agent and starts a new one with `--resume` on the same session, which reads the
		/// transcript as it is now. The history is reloaded too; the unsent message stays in the composer.
		/// The stopped agent's refused prompt left a dead end the CLI would resume; it is repaired first
		/// (docs/protocol.md §4) so the new agent loads the other app's newer turns.
		public func reloadHostedSession(_ hosted: HostedSession) async {
			await hosted.stop()
			guard let session = await storedSession(of: hosted) else { return }
			await repairStaleBranch(of: session)
			let entries = (try? await store.entries(for: session)) ?? []
			let history = await TranscriptFold.build(sessionId: session.id, entries: entries)
			let folder = session.cwd.map { URL(filePath: $0) } ?? hosted.workingDirectory ?? FileManager.default.homeDirectoryForCurrentUser
			await hosted.restart(sessionId: session.id, history: history, backend: CLIDriver(configuration: .fromSettings(workingDirectory: folder, resumeSessionId: session.id)))
		}

		/// Replaces the hosted session with a fork (`--fork-session`) of the session, carrying the unsent message over.
		public func forkHostedSession(_ hosted: HostedSession) async {
			let draft = hosted.draft
			await hosted.stop()
			guard let session = await storedSession(of: hosted) else { return }
			hostedSessions.removeAll { $0.id == hosted.id }
			await open(session, fork: true, draft: draft)
		}

		/// Appends the corrective checkpoint if `session`'s transcript ends in a refused prompt's dead end
		/// (one append-only line, only when positively detected; see `StaleBranchRepair`).
		func repairStaleBranch(of session: SessionSummary) async {
			guard let path = session.fileURL?.path(percentEncoded: false) else { return }
			let id = session.id
			_ = await Task.detached { StaleBranchRepair.repairIfNeeded(path: path, sessionId: id) }.value
		}

		/// The hosted session as currently listed (refreshed first, so it reflects the other app's turns).
		private func storedSession(of hosted: HostedSession) async -> SessionSummary? {
			guard let id = hosted.sessionId else { return nil }
			await refresh()
			return sessions.first { $0.id == id }
		}
	}
#endif
