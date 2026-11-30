import Foundation
import QuadSessions

/// Detailed process status for every session and chat (docs/protocol.md, "Session status signals").
extension Workspace {
	/// How often live sessions are re-examined while any exists.
	static let statusInterval: Duration = .milliseconds(1500)

	/// The session's status: its QuadNode chat (enriched with the monitor's view), else the monitor's status of its live
	/// or stale owner, else a cheap one from the summary.
	public func status(for session: SessionSummary, now: Date = .now) -> SessionProcessStatus {
		let monitored = processStatuses[session.id]
		if let chat = chat(for: session) { return chat.processStatus(monitored: monitored) }
		return monitored ?? SessionStatusRules.inactive(session, now: now)
	}

	/// A chat's status, also for chats whose session isn't listed yet.
	public func status(for chat: ChatModel) -> SessionProcessStatus {
		chat.processStatus(monitored: chat.sessionId.flatMap { processStatuses[$0] })
	}

	/// Re-reads the statuses of sessions with an owner record (live, or a leftover whose process died), and whether
	/// each owner has the conversation guard loaded. Only assigns when something changed, so an unchanged refresh
	/// doesn't invalidate the views.
	public func refreshStatuses() async {
		var statuses = await store.processStatuses(for: sessions)
		#if os(macOS)
			if checksGuard { statuses = await Self.markingGuardedOwners(statuses) }
		#endif
		if statuses != processStatuses { processStatuses = statuses }
	}

	/// Refreshes statuses every `statusInterval` while a session has an owner, and right after the list changed;
	/// until the calling task is cancelled. Inactive sessions cost nothing here. Also re-reads whether the
	/// conversation guard is installed (Continue in QuadNode depends on it; Settings can change it any time).
	public func watchStatuses() async {
		while !Task.isCancelled {
			if sessions.contains(where: { $0.owner != nil }) || !processStatuses.isEmpty || !chats.isEmpty {
				await refreshStatuses()
			}
			#if os(macOS)
				await refreshGuardState()
			#endif
			try? await Task.sleep(for: Self.statusInterval)
		}
	}
}
