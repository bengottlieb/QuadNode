import Foundation
import QuadSessions

#if os(macOS)
	/// A box's choice on a stored session here: Resume Here for a session nothing has open, Continue in QuadNode (without
	/// its confirmation; the caption says so) for one another app has open, then the label goes to the new, selected
	/// hosted session as its first prompt. The local analogue of `takeOverForAnotherMac`.
	extension Workspace {
		static let wrapUpTakeOverCaption = "Your choice continues this session in QuadNode."

		/// Nil (labels) for OpenAI sessions, sessions given up to another Mac, ones a hosted session already continues,
		/// and ones another app has open that can't be taken over now (`takeOverBlocker`, which the bar below explains).
		func wrapUpResponder(for session: SessionSummary) -> WrapUpResponder? {
			guard session.provider == .claude, givenUp(session) == nil, hostedSession(for: session) == nil else { return nil }
			let takingOver = session.owner != nil
			if takingOver && takeOverBlocker(for: session) != nil { return nil }
			return WrapUpResponder(isEnabled: !openingSessionIDs.contains(session.id), caption: takingOver ? Self.wrapUpTakeOverCaption : nil) { [weak self] label in
				Task { await self?.answerWrapUp(session, with: label, takingOver: takingOver) }
				return nil
			}
		}

		/// Continues `session` in a new, selected hosted session and sends `label` to it once its process has started. A
		/// second click while it opens does nothing; a refusal shows as `takeOverRefusal`.
		func answerWrapUp(_ session: SessionSummary, with label: String, takingOver: Bool) async {
			guard hostedSession(for: session) == nil, openingSessionIDs.insert(session.id).inserted else { return }
			defer { openingSessionIDs.remove(session.id) }
			do {
				guard let hosted = try await startContinuation(session.id, fork: false, takingOver: takingOver) else { return }
				if !hosted.send(text: label) { takeOverRefusal = hosted.exitError ?? "QuadNode couldn't start the session." }
			} catch is CancellationError {
				return
			} catch {
				takeOverRefusal = error.localizedDescription
			}
		}
	}
#endif
