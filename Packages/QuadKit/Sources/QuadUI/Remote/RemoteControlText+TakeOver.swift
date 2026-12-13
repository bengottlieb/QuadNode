import Foundation

/// What this Mac says about "Take Over" for a session another app has open on another Mac (docs/protocol.md §7).
extension RemoteControlText {
	static let takeOverTitle = "Take Over"
	static let takingOverTitle = "Taking Over…"

	/// What "Take Over" does, naming the Mac.
	static func takeOverCaption(_ mac: String) -> String { "Run it in QuadNode on \(mac)." }

	/// Why it can't be taken over when its Mac gave no reason.
	static func takeOverBlocked(_ mac: String) -> String { "\(mac) can't run it in QuadNode right now." }

	/// What "Take Over" does with a message typed in the composer: it goes along (`takeOverPrompt`).
	static func takeOverAndSendCaption(_ mac: String) -> String { "Run it in QuadNode on \(mac) and send your message." }

	/// The "Take Over" button's tooltip; `sendsDraft` while the composer holds a message it would send.
	static func takeOverHelp(_ phase: RemoteTakeOverPhase, nodeName mac: String, sendsDraft: Bool = false) -> String {
		switch phase {
		case .available: sendsDraft ? takeOverAndSendCaption(mac) : takeOverCaption(mac)
		case .blocked(let reason): reason
		case .inProgress: "Starting it in QuadNode on \(mac)…"
		}
	}

	/// A tooltip of the remote composer's button, plus how to get Move to this Mac… when the session can move.
	static func withMoveHint(_ help: String, isMovable: Bool) -> String {
		isMovable ? "\(help) Hold ⌥ to move the session to this Mac instead." : help
	}
}
