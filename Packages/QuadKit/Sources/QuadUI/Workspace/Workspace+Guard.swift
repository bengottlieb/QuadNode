import Foundation
import QuadSessions
#if os(macOS)
	import QuadGuardCore

	/// Recovering a hosted session whose prompt the session guard refused.
	extension Workspace {
		public func reloadHostedSession(_ hosted: HostedSession) async {
			await recover(hosted, fork: false)
		}

		public func forkHostedSession(_ hosted: HostedSession) async {
			await recover(hosted, fork: true)
		}

		private func recover(_ hosted: HostedSession, fork: Bool) async {
			guard let id = hosted.sessionId, openingSessionIDs.insert(id).inserted else { return }
			defer { openingSessionIDs.remove(id) }
			guard await hosted.stop() else { return }
			await continueSession(id, fork: fork, replacing: hosted)
		}

		/// Repair before reading history. A failed append leaves the old session and its composer intact.
		@concurrent static func repairStaleBranch(of session: SessionSummary) async throws -> Bool {
			guard let path = session.fileURL?.path(percentEncoded: false) else { return false }
			switch StaleBranchRepair.repairIfNeeded(path: path, sessionId: session.id) {
			case .notNeeded: return false
			case .repaired: return true
			case .failed:
				throw ContinuationRefusal(reason: "Couldn't repair the saved transcript. Try again after checking that the transcript is writable.")
			}
		}
	}

	struct ContinuationRefusal: LocalizedError {
		let reason: String
		var errorDescription: String? { reason }
	}
#endif
