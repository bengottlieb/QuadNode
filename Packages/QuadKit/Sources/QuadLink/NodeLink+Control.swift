import Foundation
import Nearby
import QuadModels

/// Running other nodes' commands as a session's owner (docs/protocol.md §7). A command runs only when control is
/// allowed, the sender has a live served follow of the session, it was sent within `commandLifetime` of this node's
/// clock, its id is new, and the session is hosted here with its process running (or, for a `takeOverPrompt` or
/// `takeOver`, can be taken over: `NodeLink+TakeOver.swift`); then by kind (a `reload`: `NodeLink+Reload.swift`). Anything else is answered with a rejected result and a reason.
/// A repeated id gets the first result again and doesn't run twice (one still taking over gets its answer when that
/// ends). The result goes back the way the command came (through iCloud: a result record, written once).
extension NodeLink {
	func receive(_ command: SessionCommand, via origin: NodeOrigin) {
		guard let node, command.ownerNodeID == node.id, command.senderNodeID != node.id, !ignoredNodeIDs.contains(command.senderNodeID) else { return }
		if case .nearby(let peer) = origin, nodeByPeer.updateValue(command.senderNodeID, forKey: peer.id) != command.senderNodeID { updateFollowRoutes() }
		if let result = control.results[command.id] {
			reply(result, to: command.senderNodeID, throughICloud: origin.isCloud)
			return
		}
		guard !control.takingOver.values.contains(command.id), let outcome = run(command, via: origin) else { return }
		finish(command, with: outcome, via: origin)
	}

	/// Remembers the command's result and sends it back the way the command came.
	func finish(_ command: SessionCommand, with outcome: SessionCommandResult.Outcome, via origin: NodeOrigin) {
		let result = SessionCommandResult(commandID: command.id, sessionID: command.sessionID, outcome: outcome)
		control.remember(result)
		reply(result, to: command.senderNodeID, throughICloud: origin.isCloud)
	}

	/// The command's outcome; nil when a takeover or reload started, whose result is sent when it ends.
	private func run(_ command: SessionCommand, via origin: NodeOrigin) -> SessionCommandResult.Outcome? {
		guard allowsRemoteControl else { return .rejected(.controlOff) }
		let served = servedFollows[ServedFollow.Key(follower: command.senderNodeID, session: command.sessionID)]
		guard let served, served.expiresAt > .now else { return .rejected(.notFollowing) }
		guard abs(command.sentAt.timeIntervalSinceNow) <= followSettings.commandLifetime else { return .rejected(.expired) }
		guard outgoingMoves[command.sessionID] == nil else { return .rejected(.busy) }
		guard let session = controllableSession?(command.sessionID) else {
			switch command.kind {
			case .takeOverPrompt(let text, let answering): return takeOver(for: command, prompt: text, answering: answering, via: origin)
			case .takeOver: return takeOver(for: command, prompt: nil, answering: nil, via: origin)
			default: return .rejected(.notHosted)
			}
		}
		guard session.isProcessRunning else { return .rejected(.notRunning) }
		switch command.kind {
		case .prompt(let text), .takeOverPrompt(let text, _):
			let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
			guard !text.isEmpty else { return .rejected(.emptyPrompt) }
			return session.sendPrompt(text) ? .done : .rejected(.busy)
		case .decision(let requestID, let decision):
			return answer(requestID, with: decision, in: session)
		case .takeOver:
			return .done
		case .reload:
			return reload(for: command, via: origin)
		case .interrupt:
			guard session.isTurnRunning else { return .rejected(.noTurn) }
			session.interruptTurn()
			return .done
		case .unknown(let name):
			return .rejected(.unknownCommand, detail: name.isEmpty ? nil : name)
		}
	}

	/// Allow once (with the input as this node holds it) or deny, and only the first pending request, as local
	/// answering requires; a decision that would persist a rule is refused.
	private func answer(_ requestID: String, with decision: PermissionDecision, in session: any ControllableSession) -> SessionCommandResult.Outcome {
		if case .allow(_, let rules) = decision, !rules.isEmpty { return .rejected(.notAllowed) }
		guard let first = session.controlApprovals.first, first.requestID == requestID else { return .rejected(.notWaiting) }
		let answer: PermissionDecision = switch decision {
		case .allow: .allow(updatedInput: first.request.input)
		case .deny(let message, let interrupt): .deny(message: message.isEmpty ? "The user denied this tool call." : message, interrupt: interrupt)
		}
		return session.answerApproval(requestID, with: answer) ? .done : .rejected(.notWaiting)
	}

	private func reply(_ result: SessionCommandResult, to nodeID: String, throughICloud: Bool) {
		guard let data = try? result.encoded() else { return }
		guard throughICloud else {
			Task { await send(SessionCommandResultMessage(result: data), to: nodeID) }
			return
		}
		let name = NodeCloudMessage.name(.commandResult, command: result.commandID)
		guard let node, cloudLink.own[name] == nil else { return }
		cloudSave(NodeCloudMessage(kind: .commandResult, name: name, senderNodeID: node.id, recipientNodeID: nodeID, sessionID: result.sessionID, payload: data))
	}
}
