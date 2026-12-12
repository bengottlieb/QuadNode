import Foundation
import QuadModels

/// The live state of the sessions this node serves follows of, as their owner (docs/protocol.md §7): sent to a
/// follower when its follow starts, then whenever it changes (the hosted session starts or stops, a turn starts or
/// ends, approvals appear or are answered, control is turned on or off, a session another app has open becomes
/// available to take over or not, can move or not, another app continues a hosted session), and only to nodes with a
/// served follow. A watch observes the hosted sessions, and
/// what `takeOverAvailability` reads for the others, while any follow is served.
extension NodeLink {
	/// The session's state for other nodes: not hosted here (with whether it can be taken over, while control is
	/// allowed), control off, or its process not running (in that order); otherwise controllable, with its approvals
	/// and whether another app has continued it since its last prompt.
	func liveState(of sessionID: String) -> SessionLiveState? {
		guard let node else { return nil }
		guard let session = controllableSession?(sessionID) else {
			let takeOver = allowsRemoteControl ? takeOverAvailability?(sessionID) : nil
			var question: String?
			if case .blocked? = takeOver { question = questionTakeOver?(sessionID) }
			return SessionLiveState(ownerNodeID: node.id, sessionID: sessionID, reason: .notHosted, takeOver: takeOver, questionTakeOver: question, move: liveMoveAvailability(of: sessionID))
		}
		let reason: SessionControlReason? = !allowsRemoteControl ? .controlOff : !session.isProcessRunning ? .notRunning : nil
		let isTurnRunning = session.isProcessRunning && session.isTurnRunning
		let suggestion = reason == nil && !isTurnRunning ? session.promptSuggestion : nil
		let behind = reason == nil ? continuedElsewhere?(sessionID) : nil
		return SessionLiveState(ownerNodeID: node.id, sessionID: sessionID, reason: reason, isTurnRunning: isTurnRunning, approvals: reason == nil ? session.controlApprovals : [], move: liveMoveAvailability(of: sessionID), promptSuggestion: suggestion, continuedElsewhere: behind)
	}

	/// After the served follows changed: forgets what ended follows were sent, sends a new follow the current state,
	/// and keeps the watch running while any follow is served.
	func servedFollowsChanged() {
		let sessions = Set(servedFollows.keys.map(\.session))
		if sessions != servedSessions { servedSessions = sessions }
		control.liveStatesSent = control.liveStatesSent.filter { servedFollows[$0.key] != nil }
		for key in servedFollows.keys where control.liveStatesSent[key] == nil {
			if let state = liveState(of: key.session) { deliverLiveState(state, to: key) }
		}
		if sessions.isEmpty {
			control.watch?.cancel()
			control.watch = nil
		} else {
			startLiveStateWatch()
		}
	}

	/// Sends the follower `state` unless it was the last one sent to it, by the follow's route; sends go out in order.
	private func deliverLiveState(_ state: SessionLiveState, to key: ServedFollow.Key) {
		guard control.liveStatesSent[key] != state, let data = try? state.encodedForNearby() else { return }
		control.liveStatesSent[key] = state
		if servedFollows[key]?.isCloud == true {
			cloudDeliverLiveState(data, to: key)
			return
		}
		let previous = control.sends
		control.sends = Task { [weak self] in
			await previous?.value
			await self?.send(SessionLiveStateMessage(state: data), to: key.follower)
		}
	}

	private func startLiveStateWatch() {
		guard control.watch == nil else { return }
		control.watch = Task { [weak self] in
			let states = Observations { @MainActor [weak self] in self?.currentLiveStates() ?? [:] }
			for await states in states {
				guard let self, !Task.isCancelled else { return }
				for key in servedFollows.keys {
					if let state = states[key.session] { deliverLiveState(state, to: key) }
				}
			}
		}
	}

	/// The live state of every served session; reading it tracks everything it depends on.
	private func currentLiveStates() -> [String: SessionLiveState] {
		var states: [String: SessionLiveState] = [:]
		for id in servedSessions {
			states[id] = liveState(of: id)
		}
		return states
	}
}
