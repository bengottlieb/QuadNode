import Foundation
import Nearby
import QuadModels

/// Handling the transport's events: connections coming and going, and other nodes' snapshots.
extension NodeLink {
	func handle(_ event: NearbyEvent) {
		switch event {
		case .peerConnected(let peer):
			connectedPeers[peer.id] = peer
			if let id = nodeByPeer[peer.id] { remoteNodes[id]?.isConnected = true }
			updateConnectedState()
			sendCurrentSnapshot(to: peer)
		case .peerDisconnected(let peer), .peerLost(let peer):
			// A lost Bonjour advertisement doesn't close a connection that is still open.
			guard !peer.state.isConnected, connectedPeers.removeValue(forKey: peer.id) != nil else { return }
			if let id = nodeByPeer[peer.id] {
				remoteNodes[id]?.isConnected = false
				listCloudSnapshot(of: id)
			}
			updateConnectedState()
		case .messageReceived(let message as NodeSnapshotMessage, let peer):
			receive(message, from: peer)
		case .error(let error):
			lastError = error.localizedDescription
		case .stopped:
			transportStopped()
		default:
			break
		}
	}

	/// Keeps the snapshot unless it's this node's own (another instance on this Mac, or an echo), can't be read, or is
	/// older than the one held for that node.
	private func receive(_ message: NodeSnapshotMessage, from peer: NearbyPeer) {
		guard message.version == NodeSnapshotMessage.currentVersion, let snapshot = try? NodeSnapshot.decode(message.snapshot), snapshot.node.id != node?.id else { return }
		let id = snapshot.node.id
		nodeByPeer[peer.id] = id
		let isConnected = connectedPeers[peer.id] != nil
		if let held = remoteNodes[id], held.snapshot.generatedAt > snapshot.generatedAt {
			remoteNodes[id]?.isConnected = isConnected
			return
		}
		remoteNodes[id] = RemoteNode(snapshot: snapshot, receivedAt: .now, source: .nearby, isConnected: isConnected)
	}
}
