import Foundation
import QuadSessions

/// Sessions hosted in QuadNode and how they map to stored sessions and the selection.
extension Workspace {
	public var selectedSession: SessionSummary? {
		guard case .session(let id) = selection else { return nil }
		return sessions.first { $0.id == id }
	}

	public func hostedSession(id: UUID) -> HostedSession? {
		hostedSessions.first { $0.id == id }
	}

	/// The hosted session continuing this stored session, if any.
	public func hostedSession(for session: SessionSummary) -> HostedSession? {
		guard session.provider == .claude else { return nil }
		return hostedSessions.first { $0.sessionId == session.id }
	}

	/// Resume (continue in place) or fork (continue as a new session) a stored, non-live session not given up to another Mac.
	public func canContinue(_ session: SessionSummary?) -> Bool {
		guard let session else { return false }
		return !session.isReadOnly && givenUp(session) == nil && !openingSessionIDs.contains(session.id) && hostedSession(for: session) == nil
	}

	/// Adds a hosted session to "Running in QuadNode". When its process later exits cleanly it is removed again;
	/// after a failure it stays (marked Exited) until dismissed.
	public func add(_ hosted: HostedSession, select: Bool = true) {
		hostedSessions.append(hosted)
		if select { selection = .hosted(hosted.id) }
		hosted.onExit = { [weak self] hosted in
			guard hosted.exitError == nil else { return }
			Task { await self?.remove(hosted) }
		}
	}

	/// The hosted session shown for the current selection (selected directly, or continuing the selected session).
	public var selectedHostedSession: HostedSession? {
		switch selection {
		case .hosted(let id): hostedSession(id: id)
		case .session: selectedSession.flatMap(hostedSession(for:))
		case nil: nil
		}
	}

	/// Stops the hosted session's agent and removes it from "Running in QuadNode".
	public func close(_ hosted: HostedSession) async {
		guard closingHostedIDs.insert(hosted.id).inserted else { return }
		defer { closingHostedIDs.remove(hosted.id) }
		if await hosted.stop() { await remove(hosted) }
	}

	/// Removes a hosted session whose process has ended; if it was selected, its stored session is selected instead.
	public func remove(_ hosted: HostedSession) async {
		let wasSelected = selectedHostedSession?.id == hosted.id
		hostedSessions.removeAll { $0.id == hosted.id }
		guard wasSelected else { return }
		selection = hosted.sessionId.map(SidebarSelection.session)
		await refresh()
	}
}
