import Foundation
import QuadLink
import QuadModels
import QuadSessions

/// What this Mac says about controlling a session on another Mac, in the user's terms (docs/protocol.md §7).
enum RemoteControlText {
	/// The one line shown instead of the composer: why the session can only be followed from here.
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

	/// A short line about a command that didn't go through; nil while it's sending or once it's done.
	static func problem(_ status: SentCommand.Status?, nodeName mac: String) -> String? {
		switch status {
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
		case .unknownCommand: "\(mac) doesn't support that; it may need a newer QuadNode."
		case .tooLong: "That's too long to send to \(mac) through iCloud."
		default: "\(mac) didn't accept it."
		}
	}
}
