import Foundation
import Nearby
import QuadModels

/// How this node reaches another node right now, for node-to-node messages (following transcripts and controlling
/// sessions). The one place that decides: today Nearby when the node is connected, else nothing. The iCloud path adds a
/// case here and a branch in `send(_:to:)`.
enum NodeRoute {
	case nearby(NearbyPeer)
	case unreachable
}

extension NodeLink {
	func route(to nodeID: String) -> NodeRoute {
		guard transport != nil else { return .unreachable }
		for (peerID, id) in nodeByPeer where id == nodeID {
			if let peer = connectedPeers[peerID] { return .nearby(peer) }
		}
		return .unreachable
	}

	func canReach(_ nodeID: String) -> Bool {
		if case .nearby = route(to: nodeID) { true } else { false }
	}

	/// Sends `message` to the node by its current route; false when it can't be reached or the send failed.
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
