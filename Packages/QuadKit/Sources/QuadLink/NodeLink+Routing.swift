import Foundation
import Nearby
import QuadModels

/// How this node reaches another node right now, for node-to-node messages (following transcripts and controlling
/// sessions). The one place that decides: Nearby while the node is connected on the local network; otherwise iCloud
/// while this node's iCloud side is on and the other node's iCloud snapshot is fresh (published within
/// `cloudKeepAlive` + `cloudInterval`, and not saying it went to sleep); otherwise nothing.
enum NodeRoute {
	case nearby(NearbyPeer)
	case cloud
	case unreachable

	var isCloud: Bool {
		if case .cloud = self { true } else { false }
	}
}

/// How a message from another node arrived, so the answer goes back the same way.
enum NodeOrigin {
	case nearby(NearbyPeer)
	case cloud

	var isCloud: Bool {
		if case .cloud = self { true } else { false }
	}
}

extension NodeLink {
	/// A node that publishes nothing new still republishes every 20 minutes, so it's known to be up.
	public static let defaultCloudKeepAlive: Duration = .seconds(1_200)

	func route(to nodeID: String) -> NodeRoute {
		if transport != nil {
			for (peerID, id) in nodeByPeer where id == nodeID {
				if let peer = connectedPeers[peerID] { return .nearby(peer) }
			}
		}
		if isCloudStarted, let remote = cloudNodes[nodeID], isFreshInCloud(remote) { return .cloud }
		return .unreachable
	}

	func canReach(_ nodeID: String) -> Bool {
		if case .unreachable = route(to: nodeID) { false } else { true }
	}

	/// How long an iCloud snapshot says its node is up: a node republishes at least every `cloudKeepAlive`, and a publish
	/// may wait up to `cloudInterval`.
	public var cloudFreshness: TimeInterval {
		let limit = cloudKeepAlive + cloudInterval
		return Double(limit.components.seconds) + Double(limit.components.attoseconds) / 1e18
	}

	/// Published within `cloudFreshness` and not asleep (`RemoteNode.isFresh(within:now:)`; an iCloud copy's
	/// `lastHeardAt` is its publish date).
	func isFreshInCloud(_ remote: RemoteNode, now: Date = .now) -> Bool {
		remote.isFresh(within: cloudFreshness, now: now)
	}

	/// After connections change or iCloud snapshots arrive: follows whose owner went away are unreachable (and lose their
	/// live state); those whose owner came back, or that move between Nearby and iCloud, ask again from their cursor.
	func updateFollowRoutes() {
		for (key, followed) in followedTranscripts {
			let route = route(to: key.nodeID)
			let reachable = if case .unreachable = route { false } else { true }
			if !reachable { clearControl(key) }
			if !reachable, followed.status != .unreachable { followedTranscripts[key]?.status = .unreachable }
			if !reachable, followed.isThroughICloud { followedTranscripts[key]?.isThroughICloud = false }
			if reachable, followed.status == .unreachable || followed.isThroughICloud != route.isCloud { sendFollow(key) }
		}
	}

	/// Sends `message` to the node over the local network; false when it isn't connected or the send failed. (Through
	/// iCloud, messages are records: `NodeLink+CloudRecords.swift`.)
	@discardableResult func send<Message: NearbyMessage>(_ message: Message, to nodeID: String) async -> Bool {
		guard case .nearby(let peer) = route(to: nodeID), let transport else { return false }
		do {
			try await transport.send(message, to: peer)
			return true
		} catch {
			return false
		}
	}
}
