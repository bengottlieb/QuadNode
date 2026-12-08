import Foundation
import QuadSessions

/// Detailed process status for every session and hosted session (docs/protocol.md, "Session status signals").
extension Workspace {
	/// How often live sessions are re-examined while any exists.
	static let statusInterval: Duration = .milliseconds(1500)

	/// The session's status: its hosted session (enriched with the monitor's view), else the monitor's status of its live
	/// or stale owner, else a cheap one from the summary. A remote session's comes from what its node published.
	public func status(for session: SessionSummary, now: Date = .now) -> SessionProcessStatus {
		if let remote = session.remote { return SessionProcessStatus(remote: remote, isHidden: session.isHidden) }
		let monitored = processStatuses[session.id]
		if let hosted = hostedSession(for: session) { return hosted.processStatus(monitored: monitored) }
		return monitored ?? SessionStatusRules.inactive(session, now: now)
	}

	/// A hosted session's status, also for hosted sessions whose session isn't listed yet.
	public func status(for hosted: HostedSession) -> SessionProcessStatus {
		hosted.processStatus(monitored: hosted.sessionId.flatMap { processStatuses[$0] })
	}

	/// Re-reads the statuses of sessions with an owner record (live, or a leftover whose process died), and whether
	/// each owner has the session guard loaded. Only assigns when something changed, so an unchanged refresh
	/// doesn't invalidate the views.
	public func refreshStatuses() async {
		var statuses = await store.processStatuses(for: sessions.filter { $0.provider == .claude })
		#if os(macOS)
			if checksGuard { statuses = await Self.markingGuardedOwners(statuses) }
		#endif
		if statuses != processStatuses { processStatuses = statuses }
	}

	/// Refreshes statuses every `statusInterval` while a session has an owner, and right after the list changed;
	/// until the calling task is cancelled. Inactive sessions cost nothing here. Also re-reads whether the
	/// session guard is installed (Continue in QuadNode depends on it; Settings can change it any time), re-reads the
	/// working copies of sessions whose turn just ended, and publishes this node's snapshot while sharing is on.
	public func watchStatuses() async {
		while !Task.isCancelled {
			if sessions.contains(where: { $0.owner != nil }) || !processStatuses.isEmpty || !hostedSessions.isEmpty {
				await refreshStatuses()
			}
			refreshPendingChangesAfterTurns()
			publishNodeSnapshot()
			#if os(macOS)
				await refreshGuardState()
			#endif
			try? await Task.sleep(for: Self.statusInterval)
		}
	}
}
