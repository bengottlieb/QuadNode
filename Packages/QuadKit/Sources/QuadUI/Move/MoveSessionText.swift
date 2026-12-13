import Foundation

/// What QuadNode says about moving a session between Macs (docs/protocol.md §9); the link's own reasons are
/// `SessionMoveText`. Owner reasons are shown on the other Mac, so they say "that Mac".
enum MoveSessionText {
	static let moveTitle = "Move to this Mac…"
	static let guardOff = "The session guard is off on that Mac. Turn it on in QuadNode's Settings there."
	static let guardOutdated = "The session guard on that Mac is out of date. Quit and reopen QuadNode there to update it."
	static let hostedWorking = "It's working in QuadNode on that Mac."
	static let hostedWaiting = "It's waiting for an approval in QuadNode on that Mac."
	static let hostedSending = "It's sending a prompt in QuadNode on that Mac."

	static func notARepository(_ project: String) -> String {
		"\(project) isn't a git repository with a remote, so this Mac can't find its own copy of it."
	}

	static func noCheckout(_ project: String) -> String {
		"There's no checkout of \(project) on this Mac. Clone it here, or choose the folder of an existing checkout."
	}

	static func wrongFolder(_ project: String) -> String {
		"That folder isn't a checkout of \(project)."
	}

	static func waiting(for mac: String) -> String { "Asking \(mac)…" }
	static func unreachable(_ mac: String) -> String { "\(mac) can't be reached right now." }

	static func movedTo(_ mac: String) -> String { "Moved to \(mac)" }

	static func movedBar(_ mac: String) -> String {
		"This session was moved to \(mac). Continue it there, or reclaim it to continue it here."
	}

	static func progress(_ status: String, received: UInt64, total: UInt64) -> String {
		guard total > 0 else { return "\(status)…" }
		return "\(status)… \(Int((Double(received) / Double(total) * 100).rounded(.down)))%"
	}

	static func failed(_ reason: String) -> String { "Couldn't move the session: \(reason)" }
}
