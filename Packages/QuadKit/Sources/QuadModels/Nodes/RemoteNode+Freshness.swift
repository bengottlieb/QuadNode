import Foundation

/// Whether a node is still up and its published status still describes it. Over Nearby it does while connected.
/// Otherwise it does while the node was heard from recently by either path (`lastHeardAt`): a node republishes to iCloud
/// at least every keep-alive and a publish may wait up to the publish interval, so being heard from within their sum
/// (NodeLink's `cloudFreshness`) says it's still up, unless its snapshot says it went to sleep.
public extension RemoteNode {
	/// Heard from within `limit` seconds of `now`, and not saying it went to sleep. (The one rule; `NodeLink` routes
	/// through iCloud by it, on its iCloud copies.)
	func isFresh(within limit: TimeInterval, now: Date = .now) -> Bool {
		snapshot.power?.asleepSince == nil && now.timeIntervalSince(lastHeardAt) <= limit
	}

	/// The published status is current: connected over Nearby, or fresh within `cloudFreshness` (nil: only a Nearby
	/// connection counts).
	func isStatusCurrent(cloudFreshness: TimeInterval?, now: Date = .now) -> Bool {
		if isConnected { return true }
		guard let cloudFreshness else { return false }
		return isFresh(within: cloudFreshness, now: now)
	}

	/// When `isStatusCurrent` turns false on its own (nothing heard for too long); nil when it's not current now, or
	/// current because of a connection (which only an event ends).
	func statusExpiry(cloudFreshness: TimeInterval?, now: Date = .now) -> Date? {
		guard !isConnected, let cloudFreshness, isStatusCurrent(cloudFreshness: cloudFreshness, now: now) else { return nil }
		return lastHeardAt + cloudFreshness
	}
}
