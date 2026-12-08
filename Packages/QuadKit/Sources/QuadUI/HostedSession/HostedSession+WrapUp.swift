import Foundation

extension HostedSession {
	/// A box's choice goes to this session as a prompt (leaving the draft alone), once it can take one: its process runs
	/// with no turn running, no send in flight and no approval waiting.
	var wrapUpResponder: WrapUpResponder {
		let canAnswer = isProcessRunning && sendTask == nil && !fold.isTurnRunning && fold.pendingApprovals.isEmpty
		return WrapUpResponder(isEnabled: canAnswer) { [weak self] label in
			self?.send(text: label)
			return nil
		}
	}
}
