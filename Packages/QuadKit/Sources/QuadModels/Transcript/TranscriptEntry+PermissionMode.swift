import Foundation

public extension Sequence<TranscriptEntry> {
	/// The permission mode the session last ran in: whichever comes last of a `user` entry's `permissionMode` (the CLI
	/// writes it on every user line) and a `permission-mode` line (a change since, e.g. to `plan`); nil when neither
	/// exists. Not checked against the modes the CLI accepts.
	var lastPermissionMode: String? {
		var mode: String?
		for entry in self {
			switch entry {
			case .user(let message): mode = message.permissionMode ?? mode
			case .permissionMode(_, let changed): mode = changed
			default: break
			}
		}
		return mode
	}
}
