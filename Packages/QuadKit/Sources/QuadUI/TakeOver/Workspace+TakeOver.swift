import Foundation
import QuadSessions
#if os(macOS)
import QuadDriver
#endif

/// Taking over an idle session another app owns: QuadNode resumes it, and the conversation guard makes the other
/// app refuse its next prompt and ask to reload (docs/protocol.md §4). The other process isn't stopped or signalled.
extension Workspace {
	/// Why `session` can't be taken over right now; nil when it can.
	public func takeOverBlocker(for session: SessionSummary) -> TakeOverBlocker? {
		TakeOverBlocker.check(session: session, status: status(for: session), isGuardInstalled: isGuardInstalled, hasChat: chat(for: session) != nil)
	}
}

#if os(macOS)
	extension Workspace {
		/// Re-checks the session and the guard (either may have changed while the confirmation was up), then repairs a
		/// stale branch and resumes the session in a new, selected chat. Sets `takeOverRefusal` instead when it's no
		/// longer allowed.
		public func takeOver(_ session: SessionSummary) async {
			await refreshGuardState()
			await refresh()
			guard let current = sessions.first(where: { $0.id == session.id }) else {
				takeOverRefusal = "The session is no longer listed."
				return
			}
			if let blocker = takeOverBlocker(for: current) {
				takeOverRefusal = blocker.message
				return
			}
			await open(current, fork: false)
		}

		/// Reads whether the guard's hooks are registered in the CLI's settings (off the main actor).
		public func refreshGuardState() async {
			guard checksGuard else { return }
			let installed = await Self.readGuardInstalled()
			if installed != isGuardInstalled { isGuardInstalled = installed }
		}

		@concurrent private static func readGuardInstalled() async -> Bool {
			GuardInstaller().isInstalled
		}
	}
#endif
