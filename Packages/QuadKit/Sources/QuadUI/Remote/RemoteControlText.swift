import Foundation
import QuadLink
import QuadModels
import QuadSessions

/// What this Mac says about controlling a session on another Mac, in the user's terms (docs/protocol.md §7).
enum RemoteControlText {
	/// Why nothing can be sent to another Mac: sharing is off here.
	static let sharingOff = "Sharing with your other Macs is off in Settings."

	/// A question waiting as an approval in QuadNode on that Mac is answered there.
	static func answerThere(_ mac: String) -> String { "Answer it in QuadNode on \(mac)." }

	/// The one line shown instead of the composer: why the session can only be followed from here; for a session another
	/// app has open there that can't be taken over now, its Mac's reason.
	static func followOnly(_ state: SessionLiveState, remote: RemoteSession) -> String {
		if case .blocked(let reason)? = state.takeOver, !reason.isEmpty { return reason }
		return followOnly(state.reason ?? .notHosted, remote: remote)
	}

	static func followOnly(_ reason: SessionControlReason, remote: RemoteSession) -> String {
		let mac = remote.nodeName
		switch reason {
		case .controlOff:
			return "Control from other Macs is off on \(mac)."
		case .notRunning:
			return "Its agent isn't running on \(mac), so you can only follow it here."
		case .notHosted:
			let app = remote.session.ownerApp.flatMap(SessionProcessStatus.App.init(rawValue:))
			if let app, app != .quadNode { return "It's running in another app on \(mac), so you can only follow it here." }
			return "It isn't running in QuadNode on \(mac), so you can only follow it here."
		default:
			return "\(mac) doesn't allow control of this session."
		}
	}

	/// The line above the composer saying where a prompt goes, when that isn't simply the hosted session.
	static func caption(_ mode: RemoteSendMode, nodeName mac: String) -> String? {
		switch mode {
		case .prompt: nil
		case .takeOver: "Your prompt continues this session in QuadNode on \(mac)."
		}
	}

	static let takeOverTitle = "Take Over"
	static let takingOverTitle = "Taking Over…"

	/// What "Take Over" does, naming the Mac.
	static func takeOverCaption(_ mac: String) -> String { "Run it in QuadNode on \(mac)." }

	/// Why it can't be taken over when its Mac gave no reason.
	static func takeOverBlocked(_ mac: String) -> String { "\(mac) can't run it in QuadNode right now." }

	/// The "Take Over" button's tooltip.
	static func takeOverHelp(_ phase: RemoteTakeOverPhase, nodeName mac: String) -> String {
		switch phase {
		case .available: takeOverCaption(mac)
		case .blocked(let reason): reason
		case .inProgress: "Starting it in QuadNode on \(mac)…"
		}
	}

	/// A short line about a command that didn't go through; nil while it's sending or once it's done. For a prompt-less
	/// takeover, `notHosted` and `unknownCommand` also mean its Mac's QuadNode may predate it.
	static func problem(_ status: SentCommand.Status?, nodeName mac: String, takingOver: Bool = false) -> String? {
		switch status {
		case .rejected(.notHosted, _)? where takingOver, .rejected(.unknownCommand, _)? where takingOver:
			"Couldn't take it over in QuadNode on \(mac). It may not be open there any more, or \(mac) may need a newer QuadNode."
		case .rejected(.takeOverRefused, let detail?)? where !detail.isEmpty: "Couldn't continue it in QuadNode on \(mac): \(detail)"
		case .rejected(let reason, _)?: rejection(reason, nodeName: mac)
		case .noAnswer?: "\(mac) didn't answer. It may still go through."
		case .unreachable?: "Couldn't reach \(mac)."
		default: nil
		}
	}

	private static func rejection(_ reason: SessionControlReason, nodeName mac: String) -> String {
		switch reason {
		case .controlOff: "Control from other Macs is off on \(mac)."
		case .notFollowing: "\(mac) wasn't sending this session just then. Try again."
		case .expired: "It reached \(mac) too late. Try again."
		case .notHosted, .notRunning: "The session isn't running in QuadNode on \(mac) any more."
		case .busy: "\(mac) is still sending the previous prompt. Try again."
		case .emptyPrompt: "Type a prompt first."
		case .notWaiting: "That request isn't waiting any more."
		case .notAllowed: "Only Allow and Deny work from another Mac."
		case .noTurn: "Nothing is running to stop."
		case .takeOverRefused: "Couldn't continue it in QuadNode on \(mac)."
		case .unknownCommand: "\(mac) doesn't support that; it may need a newer QuadNode."
		case .tooLong: "That's too long to send to \(mac) through iCloud."
		default: "\(mac) didn't accept it."
		}
	}
}
