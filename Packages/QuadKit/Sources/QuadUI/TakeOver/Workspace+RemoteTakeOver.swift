import Foundation
import QuadLink
import QuadModels
import QuadSessions

#if os(macOS)
	/// A prompt from another Mac for a session another app has open here (docs/protocol.md §7): the same Continue in
	/// QuadNode as locally (`TakeOverBlocker`, re-checked when the command arrives), then the prompt goes to the new
	/// hosted session, which other Macs then control like any hosted session. `NodeLink.takeOverAvailability` and
	/// `takeOverSession` call these.
	extension Workspace {
		/// What other Macs are told about taking over `id`: available, blocked with the blocker's message, or nil when it
		/// doesn't apply (not a session this node publishes, history only, or no other app has it open).
		func remoteTakeOver(_ id: String) -> SessionTakeOver? {
			guard let session = sessions.first(where: { $0.id == id }), session.provider == .claude, NodeSnapshot.isPublished(session), givenUp(session) == nil else { return nil }
			switch takeOverBlocker(for: session) {
			case nil: return .available
			case .historyOnly?, .onAnotherMac?, .notOwnedElsewhere?: return nil
			case let blocker?: return .blocked(reason: blocker.message)
			}
		}

		/// Continues `id` in a new hosted session as Continue in QuadNode does, but without selecting it (this Mac's
		/// window stays where it is) and without the refusal alert (the refusal goes back to the other Mac), then sends
		/// `prompt` to it once its process has started.
		func takeOverForAnotherMac(_ id: String, prompt: String) async -> SessionCommandResult.Outcome {
			guard let session = sessions.first(where: { $0.id == id }), remoteTakeOver(id) != nil else { return .rejected(.notHosted) }
			guard hostedSession(for: session) == nil, openingSessionIDs.insert(id).inserted else { return .rejected(.busy) }
			defer { openingSessionIDs.remove(id) }
			do {
				guard let hosted = try await startContinuation(id, fork: false, takingOver: true, select: false) else { return .rejected(.busy) }
				if hosted.send(text: prompt) { return .done }
				return .rejected(.takeOverRefused, detail: hosted.exitError ?? "QuadNode couldn't start the session.")
			} catch {
				return .rejected(.takeOverRefused, detail: error.localizedDescription)
			}
		}
	}
#endif
