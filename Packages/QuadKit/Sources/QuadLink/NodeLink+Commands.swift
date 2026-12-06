import Foundation
import QuadModels

/// Controlling another node's session as a follower (docs/protocol.md §7): the owner's live state of each followed
/// session is kept in `liveStates` while it's followed and reachable; commands go to the owner by its current route
/// and are tracked in `sentCommands` until its answer, or until `commandTimeout` (`cloudCommandTimeout` through
/// iCloud) passes without one. Through iCloud a command is a request record, deleted once answered.
extension NodeLink {
	/// Sends `kind` to the owner of the followed session `key` and returns the command's id; its status is in
	/// `sentCommands`. Without a route to the owner it's `.unreachable` at once.
	@discardableResult public func sendCommand(_ kind: SessionCommand.Kind, to key: TranscriptFollowKey) -> UUID {
		let id = UUID()
		let route = route(to: key.nodeID)
		guard let node, canReach(key.nodeID), let data = try? SessionCommand(id: id, senderNodeID: node.id, ownerNodeID: key.nodeID, sessionID: key.sessionID, kind: kind).encoded() else {
			sentCommands[id] = SentCommand(key: key, status: .unreachable)
			return id
		}
		if route.isCloud {
			sendCloudCommand(id, data: data, to: key)
			return id
		}
		sentCommands[id] = SentCommand(key: key, status: .sending)
		let timeout = followSettings.commandTimeout
		Task { [weak self] in
			guard await self?.send(SessionCommandMessage(command: data), to: key.nodeID) == true else {
				self?.settle(id, as: .unreachable)
				return
			}
			try? await Task.sleep(for: timeout)
			self?.settle(id, as: .noAnswer)
		}
		return id
	}

	func receive(_ result: SessionCommandResult) {
		guard let status = sentCommands[result.commandID]?.status, status == .sending || status == .noAnswer else { return }
		switch result.outcome {
		case .done: sentCommands[result.commandID]?.status = .done
		case .rejected(let reason, let detail): sentCommands[result.commandID]?.status = .rejected(reason, detail: detail)
		}
	}

	/// Keeps the owner's live state of a session this node follows; ignores one for any other session.
	func receive(_ state: SessionLiveState) {
		let key = TranscriptFollowKey(nodeID: state.ownerNodeID, sessionID: state.sessionID)
		guard followedTranscripts[key] != nil, liveStates[key] != state else { return }
		liveStates[key] = state
	}

	/// Forgets the session's live state (it's no longer followed, or its owner can't be reached); with
	/// `forgettingCommands`, its commands too.
	func clearControl(_ key: TranscriptFollowKey, forgettingCommands: Bool = false) {
		if liveStates[key] != nil { liveStates[key] = nil }
		if forgettingCommands, sentCommands.values.contains(where: { $0.key == key }) { sentCommands = sentCommands.filter { $0.value.key != key } }
	}

	/// Writes the command record: too long for one is rejected at once, no iCloud side is unreachable.
	private func sendCloudCommand(_ id: UUID, data: Data, to key: TranscriptFollowKey) {
		guard let node else { return }
		let message = NodeCloudMessage(kind: .command, name: NodeCloudMessage.name(.command, command: id), senderNodeID: node.id, recipientNodeID: key.nodeID, sessionID: key.sessionID, payload: data)
		guard message.fitsBudget else {
			sentCommands[id] = SentCommand(key: key, status: .rejected(.tooLong, detail: nil))
			return
		}
		guard cloudSave(message) else {
			sentCommands[id] = SentCommand(key: key, status: .unreachable)
			return
		}
		sentCommands[id] = SentCommand(key: key, status: .sending)
		let timeout = followSettings.cloudCommandTimeout
		Task { [weak self] in
			try? await Task.sleep(for: timeout)
			self?.settle(id, as: .noAnswer)
		}
	}

	/// A command still sending gets `status` (unreachable, or no answer after the timeout).
	private func settle(_ id: UUID, as status: SentCommand.Status) {
		guard sentCommands[id]?.status == .sending else { return }
		sentCommands[id]?.status = status
	}
}
