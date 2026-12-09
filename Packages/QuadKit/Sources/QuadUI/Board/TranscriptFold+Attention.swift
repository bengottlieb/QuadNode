import Foundation

extension TranscriptFold {
	/// One line saying why the hosted session waits on the user (a pending approval or a blocked prompt); nil when it doesn't.
	public var attentionReason: String? {
		if let first = pendingApprovals.first {
			let tool = first.request.displayName ?? first.request.toolName
			return pendingApprovals.count == 1 ? "Approve \(tool)" : "Approve \(tool) and \(pendingApprovals.count - 1) more"
		}
		guard let blockedPrompt else { return nil }
		if blockedPrompt.isContinuedElsewhere { return "Continued elsewhere — reload to send" }
		if blockedPrompt.isMoved { return "Moved to another Mac" }
		return "Prompt blocked: \(blockedPrompt.reason.strippingANSI)"
	}

	/// Since when the hosted session waits on the user: the oldest pending approval's arrival, else the blocked prompt's
	/// refusal; nil when nothing waits.
	public var waitingSince: Date? {
		pendingApprovals.first?.receivedAt ?? blockedPrompt?.at
	}
}
