import Foundation
import QuadModels

/// What the composer's Send does for a session on another Mac (docs/protocol.md §7): a prompt to the session hosted in
/// QuadNode there, or, for a session another app has open there, a prompt that first continues it in QuadNode there.
/// Nil (from `init`) when the session can only be followed.
enum RemoteSendMode: Hashable {
	case prompt
	case takeOver

	init?(_ state: SessionLiveState) {
		switch (state.reason, state.takeOver) {
		case (nil, _): self = .prompt
		case (.notHosted?, .available?): self = .takeOver
		default: return nil
		}
	}

	func command(_ text: String) -> SessionCommand.Kind {
		switch self {
		case .prompt: .prompt(text: text)
		case .takeOver: .takeOverPrompt(text: text)
		}
	}
}
