import Foundation
import QuadLink
import QuadModels
import QuadSessions

/// A session on another Mac: a choice goes there as the remote composer's Send would (`RemoteSendMode`, docs/protocol.md
/// §7), so a session another app has open there is first continued in QuadNode there. The composer's own caption, just
/// below, already says so, so the box has none.
extension WrapUpResponder {
	/// Nil while that Mac only lets the session be followed.
	@MainActor init?(nodeLink: NodeLink?, remote: RemoteSession) {
		guard let responder = NextPromptRoute(nodeLink: nodeLink, remote: remote).responder else { return nil }
		self = responder
	}

	/// Sends `command(text)` to the session there and tracks its result.
	@MainActor init(nodeLink: NodeLink, key: TranscriptFollowKey, mac: String, isEnabled: Bool, caption: String? = nil, command: @escaping (String) -> SessionCommand.Kind) {
		self.init(isEnabled: isEnabled, caption: caption) { text in
			nodeLink.sendCommand(command(text), to: key)
		} status: { id in
			switch nodeLink.sentCommands[id]?.status {
			case .sending?: .sending
			case .done?: .sent
			case let status: RemoteControlText.problem(status, nodeName: mac).map(Progress.problem)
			}
		}
	}
}

extension NextPromptRoute {
	/// The remote composer's route, or why there's none: sharing off, nothing heard from that Mac about the session yet
	/// (or it can't be reached), or that Mac only lets it be followed (`RemoteControlText.followOnly`).
	@MainActor init(nodeLink: NodeLink?, remote: RemoteSession) {
		let mac = remote.nodeName
		guard let nodeLink else { self = .unavailable(RemoteControlText.sharingOff); return }
		let key = TranscriptFollowKey(nodeID: remote.node.id, sessionID: remote.session.id)
		guard let state = nodeLink.liveStates[key] else {
			self = .unavailable(remote.isStatusCurrent ? MoveSessionText.waiting(for: mac) : MoveSessionText.unreachable(mac))
			return
		}
		guard let mode = RemoteSendMode(state) else { self = .unavailable(RemoteControlText.followOnly(state, remote: remote)); return }
		self = .available(WrapUpResponder(nodeLink: nodeLink, key: key, mac: mac, isEnabled: !state.isTurnRunning, command: mode.command))
	}

	/// For the question card answering `toolUseID`: the same route, except while that Mac's hosted session has approvals
	/// waiting (an AskUserQuestion there is answered on that Mac; a prompt now would only queue behind it), and that a
	/// takeover blocked only by the app there waiting on this very question is offered anyway (`questionTakeOver`), with
	/// the warning not to answer it there too.
	@MainActor static func question(nodeLink: NodeLink?, remote: RemoteSession, answering toolUseID: String) -> NextPromptRoute {
		let key = TranscriptFollowKey(nodeID: remote.node.id, sessionID: remote.session.id)
		guard let nodeLink, let state = nodeLink.liveStates[key] else { return NextPromptRoute(nodeLink: nodeLink, remote: remote) }
		if !state.approvals.isEmpty { return .unavailable(RemoteControlText.answerThere(remote.nodeName)) }
		guard RemoteSendMode(state) == nil, state.questionTakeOver == toolUseID else { return NextPromptRoute(nodeLink: nodeLink, remote: remote) }
		let app = remote.session.ownerApp.flatMap(SessionProcessStatus.App.init(rawValue:))?.displayName
		return .available(WrapUpResponder(nodeLink: nodeLink, key: key, mac: remote.nodeName, isEnabled: !state.isTurnRunning, caption: TakeOverBlocker.questionWarning(app: app)) { text in
			.takeOverPrompt(text: text, answering: toolUseID)
		})
	}
}
