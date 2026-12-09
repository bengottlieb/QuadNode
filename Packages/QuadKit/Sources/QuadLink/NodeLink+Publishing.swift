import Foundation
import Nearby
import QuadModels

/// Sending this node's snapshot: only when its bytes change, at most once per `broadcastInterval` (always the latest),
/// and straight to a node that has just connected. iCloud gets it too, far less often (`NodeLink+CloudPublishing.swift`).
extension NodeLink {
	/// Hands the link this node's current snapshot, with `color` stamped into its node. A snapshot that differs from the
	/// previous one only in `generatedAt` keeps the previous one (and its bytes), so an unchanged node sends nothing.
	public func publish(_ snapshot: NodeSnapshot) {
		var snapshot = snapshot
		snapshot.node.color = color
		if var unchanged = localSnapshot {
			unchanged.generatedAt = snapshot.generatedAt
			if unchanged == snapshot { return }
		}
		guard let data = try? snapshot.encodedForNearby() else { return }
		localSnapshot = snapshot
		payload = data
		scheduleBroadcast()
		scheduleCloudPublish()
	}

	/// Sends the latest bytes once the interval since the last broadcast has passed; one pending send at a time picks up
	/// whatever is latest when it fires.
	func scheduleBroadcast() {
		guard transport != nil, pendingBroadcast == nil, payload != nil, payload != lastSentPayload else { return }
		let wait = lastBroadcast.map { max(.zero, $0.advanced(by: broadcastInterval) - ContinuousClock.now) } ?? .zero
		pendingBroadcast = Task { [weak self] in
			do { try await Task.sleep(for: wait) } catch { return }
			await self?.broadcast()
		}
	}

	func broadcast() async {
		pendingBroadcast = nil
		guard let transport, let payload, payload != lastSentPayload else { return }
		lastSentPayload = payload
		lastBroadcast = .now
		// One send per peer: a failed send to one node doesn't hold back the others (Nearby's `broadcast` stops at the first).
		let message = NodeSnapshotMessage(snapshot: payload)
		for peer in connectedPeers.values {
			try? await transport.send(message, to: peer)
		}
	}

	/// A node that just connected gets the current snapshot at once, whatever was broadcast before.
	func sendCurrentSnapshot(to peer: NearbyPeer) {
		guard let transport, let payload else { return }
		let message = NodeSnapshotMessage(snapshot: payload)
		Task { try? await transport.send(message, to: peer) }
	}
}
