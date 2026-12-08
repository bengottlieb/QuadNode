import Foundation
import QuadLink
import QuadModels
import QuadSessions

#if os(macOS)
	/// The Move to This Mac sheet's flow (docs/protocol.md §9), also for Reclaim: follow the session (its Mac only
	/// serves live state and moves to a follower), ask once the live state says it can move, find the folder once the
	/// offer came, and on Move confirm it with that folder. The follow is held until the move ends, so it also works for a
	/// session nothing else here follows.
	extension Workspace {
		/// Opens the sheet for the session `remote` on another Mac.
		public func requestMove(of remote: RemoteSession, title: String) {
			let key = TranscriptFollowKey(nodeID: remote.node.id, sessionID: remote.session.id)
			moveRequest = MoveRequest(key: key, nodeName: remote.nodeName, title: title, project: remote.project)
		}

		/// Reclaim…: moves a session this node gave up back from the Mac it went to.
		public func requestReclaim(of session: SessionSummary) {
			guard let away = givenUp(session) else { return }
			let key = TranscriptFollowKey(nodeID: away.nodeID, sessionID: session.rawID)
			moveRequest = MoveRequest(key: key, nodeName: away.displayName, title: session.displayTitle, project: nil)
		}

		/// While the sheet is up (its task): follows, prepares when the live state allows it and resolves the folder for
		/// the offer. Leaving without a started move calls it off and stops following.
		public func runMoveRequest(_ key: TranscriptFollowKey) async {
			guard let nodeLink else { return }
			nodeLink.startFollowing(key)
			var moveID: UUID?
			defer { endMoveRequest(key, moveID: moveID) }
			for await (move, offer) in Observations({ @MainActor in (nodeLink.liveStates[key]?.move, self.moveRequest?.moveID.flatMap { nodeLink.incomingMoves[$0]?.offer }) }) {
				guard moveRequest?.key == key else { return }
				if move == .available, moveID == nil {
					moveID = nodeLink.prepareMove(key)
					moveRequest?.moveID = moveID
				}
				if let offer, moveRequest?.destination == nil, moveRequest?.folderProblem == nil {
					await resolveMoveDestination(offer: offer)
				}
			}
		}

		/// Move: confirms the offer with the chosen folder and closes the sheet; progress shows in the banner.
		public func confirmMoveRequest() {
			guard let request = moveRequest, let id = request.moveID, let destination = request.destination, let nodeLink else { return }
			moveDestinations[id] = destination
			nodeLink.confirmMove(id)
			moveRequest = nil
		}

		private func endMoveRequest(_ key: TranscriptFollowKey, moveID: UUID?) {
			guard let nodeLink else { return }
			guard let moveID, let move = nodeLink.incomingMoves[moveID], move.isUnderWay else {
				if let moveID { nodeLink.cancelMove(moveID) }
				nodeLink.stopFollowing(key)
				return
			}
			Task {
				for await finished in Observations({ @MainActor in nodeLink.incomingMoves[moveID]?.isUnderWay != true }) where finished { break }
				moveDestinations[moveID] = nil
				nodeLink.stopFollowing(key)
			}
		}
	}
#endif
