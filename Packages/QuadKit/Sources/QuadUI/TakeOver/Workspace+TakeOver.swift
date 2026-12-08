import Foundation
import QuadSessions
#if os(macOS)
	import QuadDriver
	import QuadGuardCore
	import Synchronization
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
			await open(session, fork: false, takingOver: true)
		}

		/// Reads whether the guard's hooks are registered in the CLI's settings, and whether its installed helper is the
		/// app's own (off the main actor).
		public func refreshGuardState() async {
			guard checksGuard else { return }
			let (installed, current) = await Self.readGuardInstalled()
			if installed != isGuardInstalled { isGuardInstalled = installed }
			if current != isGuardHelperCurrent { isGuardHelperCurrent = current }
		}

		/// At launch: recopies the bundled guard helper over an outdated installed one while the guard is installed (an
		/// older app's helper blocks moving sessions away), then re-reads the guard state.
		public func refreshOutdatedGuardHelper() {
			guard checksGuard else { return }
			Task {
				await BlockingIO.run { _ = try? GuardInstaller().refreshHelperIfOutdated() }
				await refreshGuardState()
			}
		}

		/// The helper is hashed again only when the installed file's modification date or size changed.
		@concurrent private static func readGuardInstalled() async -> (installed: Bool, helperCurrent: Bool) {
			let installer = GuardInstaller()
			let attributes = try? FileManager.default.attributesOfItem(atPath: installer.helperURL.path)
			let stamp = "\((attributes?[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0) \((attributes?[.size] as? NSNumber)?.intValue ?? -1)"
			let current = helperCheck.withLock { $0?.stamp == stamp ? $0?.isCurrent : nil } ?? {
				let isCurrent = installer.isHelperCurrent()
				helperCheck.withLock { $0 = (stamp, isCurrent) }
				return isCurrent
			}()
			return (installer.isInstalled, current)
		}

		nonisolated private static let helperCheck = Mutex<(stamp: String, isCurrent: Bool)?>(nil)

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
