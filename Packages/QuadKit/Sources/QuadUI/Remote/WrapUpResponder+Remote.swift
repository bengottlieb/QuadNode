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
		guard let nodeLink else { return nil }
		let key = TranscriptFollowKey(nodeID: remote.node.id, sessionID: remote.session.id)
		guard let state = nodeLink.liveStates[key], let mode = RemoteSendMode(state) else { return nil }
		let mac = remote.nodeName
		self.init(isEnabled: !state.isTurnRunning) { label in
			nodeLink.sendCommand(mode.command(label), to: key)
		} status: { id in
			switch nodeLink.sentCommands[id]?.status {
			case .sending?: .sending
			case .done?: .sent
			case let status: RemoteControlText.problem(status, nodeName: mac).map(Progress.problem)
			}
		}
	}
}
