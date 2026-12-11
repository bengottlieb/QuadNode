import Foundation
import QuadSessions

#if os(macOS)
	/// A box's choice on a stored session here: Resume Here for a session nothing has open, Continue in QuadNode (without
	/// its confirmation; the caption says so) for one another app has open, then the label goes to the new, selected
	/// hosted session as its first prompt. The local analogue of `takeOverForAnotherMac`.
	extension Workspace {
		static let wrapUpTakeOverCaption = "Your choice continues this session in QuadNode."

		/// Nil (labels) whenever `nextPromptRoute(for:)` has no route.
		func wrapUpResponder(for session: SessionSummary) -> WrapUpResponder? {
			nextPromptRoute(for: session).responder
		}

		/// Resume Here, or Continue in QuadNode without its confirmation, then the text as the first prompt; unavailable
		/// for OpenAI sessions, sessions given up to another Mac, ones a hosted session already continues, and ones another
		/// app has open that can't be taken over now (`takeOverBlocker`).
		func nextPromptRoute(for session: SessionSummary) -> NextPromptRoute {
			guard session.provider == .claude else { return .unavailable(TakeOverBlocker.historyOnly.message) }
			if let away = givenUp(session) { return .unavailable(MoveSessionText.movedTo(away.displayName)) }
			if hostedSession(for: session) != nil { return .unavailable(TakeOverBlocker.alreadyHere.message) }
			let takingOver = session.owner != nil
			if takingOver, let blocker = takeOverBlocker(for: session) { return .unavailable(blocker.message) }
			return .available(WrapUpResponder(isEnabled: !openingSessionIDs.contains(session.id), caption: takingOver ? Self.wrapUpTakeOverCaption : nil) { [weak self] label in
				Task { await self?.answerWrapUp(session, with: label, takingOver: takingOver) }
				return nil
			})
		}

		/// A question card's answer: `nextPromptRoute(for:)`, or else, while the owner waits on that very question
		/// (`TakeOverBlocker.check(…answering:)`), the same takeover with the card's warning as the caption.
		func questionRoute(for session: SessionSummary, answering toolUseID: String) -> NextPromptRoute {
			let route = nextPromptRoute(for: session)
			guard route.responder == nil, session.provider == .claude, givenUp(session) == nil, hostedSession(for: session) == nil, session.owner != nil else { return route }
			let status = status(for: session)
			guard TakeOverBlocker.check(session: session, status: status, isGuardInstalled: isGuardInstalled, hasHostedSession: false, answering: toolUseID) == nil else { return route }
			let warning = TakeOverBlocker.questionWarning(app: status.owner?.app.displayName)
			return .available(WrapUpResponder(isEnabled: !openingSessionIDs.contains(session.id), caption: warning) { [weak self] text in
				Task { await self?.answerWrapUp(session, with: text, takingOver: true, answering: toolUseID) }
				return nil
			})
		}

		/// Continues `session` in a new, selected hosted session and sends `label` to it once its process has started. A
		/// second click while it opens does nothing; a refusal shows as `takeOverRefusal`.
		func answerWrapUp(_ session: SessionSummary, with label: String, takingOver: Bool, answering: String? = nil) async {
			guard hostedSession(for: session) == nil, openingSessionIDs.insert(session.id).inserted else { return }
			defer { openingSessionIDs.remove(session.id) }
			do {
				guard let hosted = try await startContinuation(session.id, fork: false, takingOver: takingOver, answering: answering) else { return }
				if !hosted.send(text: label) { takeOverRefusal = hosted.exitError ?? "QuadNode couldn't start the session." }
			} catch is CancellationError {
				return
			} catch {
				takeOverRefusal = error.localizedDescription
			}
		}
	}
#endif
