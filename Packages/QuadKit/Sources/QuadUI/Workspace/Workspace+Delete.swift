import Foundation
import QuadSessions

/// Deleting a stored session: its transcript goes to the Trash (`SessionStore.delete(_:)`, which checks ownership again).
extension Workspace {
	/// Only the agent CLI's own transcripts, and only while nothing has the session open: not hosted in QuadNode, and no
	/// owner in the listing or the live status, and not given up to another Mac.
	public func canDelete(_ session: SessionSummary) -> Bool {
		session.provider == .claude && givenUp(session) == nil && session.owner == nil && hostedSession(for: session) == nil && status(for: session).owner == nil
	}

	/// Deletes the session, then forgets its organizer entry, drops it from the selection and reloads the list; a failure
	/// is shown through `deleteError`.
	public func delete(_ session: SessionSummary) async {
		guard canDelete(session) else {
			deleteError = SessionStoreError.sessionInUse.localizedDescription
			return
		}
		do {
			try await store.delete(session)
		} catch {
			deleteError = error.localizedDescription
			return
		}
		metadata.remove(session.id)
		if selection == .session(session.id) { selection = nil }
		await refresh()
	}
}
