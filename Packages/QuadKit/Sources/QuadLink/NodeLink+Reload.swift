import Foundation
import QuadModels

/// Running another node's `reload` for a hosted session (docs/protocol.md §7): after the common rules (control allowed,
/// following, not expired, hosted and running), the app's `continuedElsewhere` must say another app continued the
/// session since its last prompt (`upToDate` otherwise), and no other takeover or reload of it may be under way
/// (`busy`). Then the app's `reloadSession` restarts it on its saved transcript, as Reload does locally; its outcome
/// (`done`, or `reloadFailed` with why) is the command's result.
extension NodeLink {
	/// Nil when the reload started; the result is sent when it ends.
	func reload(for command: SessionCommand, via origin: NodeOrigin) -> SessionCommandResult.Outcome? {
		guard let reloadSession, continuedElsewhere?(command.sessionID) != nil else { return .rejected(.upToDate) }
		guard control.takingOver[command.sessionID] == nil else { return .rejected(.busy) }
		control.takingOver[command.sessionID] = command.id
		Task { [weak self] in
			let outcome = await reloadSession(command.sessionID)
			guard let self else { return }
			if control.takingOver[command.sessionID] == command.id { control.takingOver[command.sessionID] = nil }
			finish(command, with: outcome, via: origin)
		}
		return nil
	}
}
