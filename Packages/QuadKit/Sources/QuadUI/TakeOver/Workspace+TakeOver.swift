import Foundation
import QuadSessions
#if os(macOS)
	import QuadDriver
	import QuadGuardCore
#endif

/// Continue in QuadNode: QuadNode resumes an idle session alongside the app that has it open. There's no lock: whoever
/// sends the next message continues it, and the session guard refuses the other side's next prompt until it reloads
/// (docs/protocol.md §4). The other process isn't stopped or signalled.
extension Workspace {
	/// Why `session` can't be continued in QuadNode right now; nil when it can.
	public func takeOverBlocker(for session: SessionSummary) -> TakeOverBlocker? {
		TakeOverBlocker.check(session: session, status: status(for: session), isGuardInstalled: isGuardInstalled, hasHostedSession: hostedSession(for: session) != nil)
	}
}

#if os(macOS)
	extension Workspace {
		/// Re-checks the session and the guard (either may have changed while the confirmation was up), then repairs a
		/// stale branch and resumes the session in a new, selected hosted session. Sets `takeOverRefusal` instead when it's no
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

		/// Sets `owner.isGuarded` on statuses owned by another app, from the guard's records (read only).
		@concurrent static func markingGuardedOwners(_ statuses: [String: SessionProcessStatus], store: GuardStore = GuardStore(directory: GuardStore.standardDirectory)) async -> [String: SessionProcessStatus] {
			return statuses.reduce(into: [:]) { result, entry in
				var status = entry.value
				func marked(_ owner: SessionProcessStatus.Owner) -> SessionProcessStatus.Owner {
					var owner = owner
					if owner.app != .quadNode, let pid = owner.pid {
						owner.isGuarded = GuardStore.processStart(pid).map { store.isGuarding(sessionId: entry.key, pid: pid, processStart: $0) } ?? false
					}
					return owner
				}
				status.owner = status.owner.map(marked)
				status.otherOwners = status.otherOwners.map(marked)
				result[entry.key] = status
			}
		}
	}
#endif
