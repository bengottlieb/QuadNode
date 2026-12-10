import Foundation
import Nearby
import QuadModels

/// Handling the transport's events: connections coming and going, other nodes' snapshots, following transcripts
/// (markers to serve, chunks and refusals to mirror), control (live states, commands to run, their results), and moves
/// (steps, and chunks from the node a peer is known to be).
extension NodeLink {
	func handle(_ event: NearbyEvent) {
		switch event {
		case .peerConnected(let peer):
			connectedPeers[peer.id] = peer
			if let id = nodeByPeer[peer.id] { remoteNodes[id]?.isConnected = true }
			updateConnectedState()
			sendCurrentSnapshot(to: peer)
			updateFollowRoutes()
		case .peerDisconnected(let peer), .peerLost(let peer):
			// A lost Bonjour advertisement doesn't close a connection that is still open.
			guard !peer.state.isConnected, connectedPeers.removeValue(forKey: peer.id) != nil else { return }
			ignoredPeers.remove(peer.id)
			if let id = nodeByPeer[peer.id] {
				remoteNodes[id]?.isConnected = false
				listCloudSnapshot(of: id)
			}
			updateConnectedState()
			updateFollowRoutes()
		case .messageReceived(let message as NodeSnapshotMessage, let peer):
			receive(message, from: peer)
		case .messageReceived(let message as TranscriptFollowMessage, let peer):
			guard message.version == TranscriptFollowMessage.currentVersion, let follow = try? TranscriptFollow.decode(message.follow) else { return }
			receive(follow, via: .nearby(peer))
		case .messageReceived(let message as TranscriptChunkMessage, _):
			guard message.version == TranscriptChunkMessage.currentVersion, let chunk = try? TranscriptChunk.decode(message.chunk) else { return }
			receive(chunk)
		case .messageReceived(let message as TranscriptUnavailableMessage, _):
			guard message.version == TranscriptUnavailableMessage.currentVersion, let unavailable = try? TranscriptUnavailable.decode(message.unavailable) else { return }
			receive(unavailable)
		case .messageReceived(let message as SessionLiveStateMessage, _):
			guard message.version == SessionLiveStateMessage.currentVersion, let state = try? SessionLiveState.decode(message.state) else { return }
			receive(state)
		case .messageReceived(let message as SessionCommandMessage, let peer):
			guard message.version == SessionCommandMessage.currentVersion, let command = try? SessionCommand.decode(message.command) else { return }
			receive(command, via: .nearby(peer))
		case .messageReceived(let message as SessionCommandResultMessage, _):
			guard message.version == SessionCommandResultMessage.currentVersion, let result = try? SessionCommandResult.decode(message.result) else { return }
			receive(result)
		case .messageReceived(let message as SessionMoveMessage, let peer):
			guard message.version == SessionMoveMessage.currentVersion, let move = try? SessionMove.decode(message.move) else { return }
			receive(move, via: .nearby(peer))
		case .messageReceived(let message as SessionMoveChunkMessage, let peer):
			guard message.version == SessionMoveChunkMessage.currentVersion, let chunk = try? SessionMoveChunk.decode(message.chunk), let sender = nodeByPeer[peer.id] else { return }
			receive(chunk, from: sender)
		case .error(let error):
			lastError = error.localizedDescription
		case .stopped:
			transportStopped()
		default:
			break
		}
	}

	/// Keeps the snapshot unless it's this node's own (another instance on this Mac, or an echo), can't be read, isn't
	/// accepted (`accepts(_:)`: a version below `NodeSnapshot.minimumAcceptedVersion`, or a test instance on another Mac,
	/// whose peer then isn't counted), or is older than the one held for that node.
	private func receive(_ message: NodeSnapshotMessage, from peer: NearbyPeer) {
		guard message.version == NodeSnapshotMessage.currentVersion, let snapshot = try? NodeSnapshot.decode(message.snapshot), snapshot.node.id != node?.id else { return }
		guard accepts(snapshot) else {
			if ignoredNodeIDs.contains(snapshot.node.id), ignoredPeers.insert(peer.id).inserted { updateConnectedState() }
			return
		}
		let id = snapshot.node.id
		if nodeByPeer.updateValue(id, forKey: peer.id) != id { updateFollowRoutes() }
		let isConnected = connectedPeers[peer.id] != nil
		if let held = remoteNodes[id], held.snapshot.generatedAt > snapshot.generatedAt {
			remoteNodes[id]?.isConnected = isConnected
			remoteNodes[id]?.lastHeardAt = .now
			return
		}
		remoteNodes[id] = RemoteNode(snapshot: snapshot, receivedAt: .now, source: .nearby, isConnected: isConnected, lastHeardAt: remoteNodes[id]?.lastHeardAt)
		// Only now is a peer known to be a remote client, which the connected count leaves out.
		updateConnectedState()
	}
}
