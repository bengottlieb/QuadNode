import SwiftUI
import QuadLink
import QuadModels
import QuadSessions

/// What the newest unanswered turn-ending box of a session on another Mac needs to send one of its choices there as
/// the next prompt: the remote composer's route and mode (`RemoteSendMode`, docs/protocol.md §7), so a session another
/// app has open there is first continued in QuadNode there. Nil (from `init`) while that Mac only lets it be followed.
struct WrapUpResponder {
	let nodeLink: NodeLink
	let key: TranscriptFollowKey
	let mode: RemoteSendMode
	let isTurnRunning: Bool
	let nodeName: String

	@MainActor init?(nodeLink: NodeLink?, remote: RemoteSession) {
		guard let nodeLink else { return nil }
		let key = TranscriptFollowKey(nodeID: remote.node.id, sessionID: remote.session.id)
		guard let state = nodeLink.liveStates[key], let mode = RemoteSendMode(state) else { return nil }
		self.nodeLink = nodeLink
		self.key = key
		self.mode = mode
		self.isTurnRunning = state.isTurnRunning
		self.nodeName = remote.nodeName
	}

	/// Sends the choice's label, as the desktop app does when it's clicked there.
	@MainActor func send(_ label: String) -> UUID {
		nodeLink.sendCommand(mode.command(label), to: key)
	}

	@MainActor func status(_ id: UUID) -> SentCommand.Status? {
		nodeLink.sentCommands[id]?.status
	}
}

extension EnvironmentValues {
	/// Set on a live remote transcript whose Mac takes prompts; without it a box's choices are labels.
	@Entry var wrapUpResponder: WrapUpResponder? = nil
	/// The row id of the newest box with a question and no prompt after it (`WrapUpPlacement.answerableID`): the
	/// only one whose choices can still answer it.
	@Entry var answerableWrapUpID: String? = nil
}
