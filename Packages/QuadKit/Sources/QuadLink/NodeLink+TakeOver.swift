import Foundation
import QuadModels

/// Running another node's `takeOverPrompt` or prompt-less `takeOver` for a session another app has open here
/// (docs/protocol.md §7): after the common rules (control allowed, following, not expired), a prompt (when there is
/// one) must not be empty, no other takeover of the
/// session may be under way, and the app's `takeOverAvailability` must say it's available (blocked: `takeOverRefused`
/// with its reason; not applicable: `notHosted`), unless the prompt answers (`answering`) the AskUserQuestion the app's
/// `questionTakeOver` names, the one exception (a prompt-less `takeOver` answers nothing, so never). Then the
/// app's `takeOverSession` continues it in QuadNode and sends the prompt, if any, which re-checks everything at that
/// moment; its outcome is the command's result.
extension NodeLink {
	/// Nil when the takeover started; the result is sent when it ends.
	func takeOver(for command: SessionCommand, prompt: String?, answering: String?, via origin: NodeOrigin) -> SessionCommandResult.Outcome? {
		let prompt = prompt?.trimmingCharacters(in: .whitespacesAndNewlines)
		guard prompt?.isEmpty != true else { return .rejected(.emptyPrompt) }
		guard control.takingOver[command.sessionID] == nil else { return .rejected(.busy) }
		switch takeOverAvailability?(command.sessionID) {
		case nil: return .rejected(.notHosted)
		case .blocked(let reason)?:
			guard let answering, questionTakeOver?(command.sessionID) == answering else { return .rejected(.takeOverRefused, detail: reason.isEmpty ? nil : reason) }
		case .available?: break
		}
		guard let takeOverSession else { return .rejected(.notHosted) }
		control.takingOver[command.sessionID] = command.id
		Task { [weak self] in
			let outcome = await takeOverSession(command.sessionID, prompt, answering)
			guard let self else { return }
			if control.takingOver[command.sessionID] == command.id { control.takingOver[command.sessionID] = nil }
			finish(command, with: outcome, via: origin)
		}
		return nil
	}
}
