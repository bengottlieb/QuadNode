import Foundation
import QuadLink
import QuadModels
import QuadSessions

#if os(macOS)
	/// A reload from another Mac (docs/protocol.md §7): a hosted session whose last prompt the session guard refused
	/// because another app continued the session restarts on its saved transcript, as its Reload button does here, but
	/// without the refusal alert (the refusal goes back to the other Mac). `NodeLink.continuedElsewhere` and
	/// `reloadSession` call these.
	extension Workspace {
		/// What other Macs are told while the guard's refusal stands: the refused prompt, and the app that continued the
		/// session while it still has it open; nil otherwise.
		func remoteContinuedElsewhere(_ id: String) -> SessionLiveState.ContinuedElsewhere? {
			guard let hosted = controllableSession(id), let blocked = hosted.fold.blockedPrompt, blocked.isContinuedElsewhere else { return nil }
			return SessionLiveState.ContinuedElsewhere(prompt: blocked.text, app: status(for: hosted).otherOwners.first?.app.rawValue)
		}

		/// Stops the hosted session and continues it again from its saved transcript: done once its process runs. When
		/// that's refused (the other app is working in it) or fails, the stopped copy is closed, so the session is simply
		/// open in that app again and another Mac can take it over once it may: `reloadFailed` with why.
		func reloadForAnotherMac(_ id: String) async -> SessionCommandResult.Outcome {
			guard let hosted = controllableSession(id), remoteContinuedElsewhere(id) != nil else { return .rejected(.upToDate) }
			guard openingSessionIDs.insert(id).inserted else { return .rejected(.busy) }
			defer { openingSessionIDs.remove(id) }
			guard await hosted.stop() else { return .rejected(.reloadFailed, detail: "QuadNode couldn't stop the session.") }
			var problem = "QuadNode couldn't start the session."
			do {
				guard try await startContinuation(id, fork: false, takingOver: false, replacing: hosted, select: false) != nil else { return .rejected(.busy) }
				if hosted.isProcessRunning { return .done }
				problem = hosted.exitError ?? problem
			} catch {
				problem = error.localizedDescription
			}
			await remove(hosted)
			return .rejected(.reloadFailed, detail: problem)
		}
	}
#endif
