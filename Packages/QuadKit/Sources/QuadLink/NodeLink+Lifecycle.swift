import Foundation
import Nearby
import QuadModels
import QuadSessions

/// Finding the key, and opening and closing the transport.
extension NodeLink {
	/// Starts the iCloud side once this node (and its previous id) is known (it doesn't need the key). Opens with the cached key at once (so the
	/// link works offline), then asks the account for its key: the first key when nothing was cached, or a different one
	/// after an iCloud account change, which reopens the link. Retries every `keyRetryInterval` until the account answers.
	func runLink() async {
		if node == nil {
			let nodeInfo = self.nodeInfo
			node = await BlockingIO.run(nodeInfo)
			if let node { await loadRetiredNodeID(node: node) }
		}
		await loadNodeCache()
		guard let node, !Task.isCancelled else { return }
		startCloud(node: node)
		if let cached = await keys.cachedKey(), !Task.isCancelled { await open(key: cached, node: node) }
		while !Task.isCancelled {
			do {
				let current = try await keys.currentKey()
				guard !Task.isCancelled else { return }
				if current != key {
					await close()
					guard !Task.isCancelled else { return }
					await open(key: current, node: node)
				}
				return
			} catch {
				guard !Task.isCancelled else { return }
				if transport == nil { state = .unavailable(reason: error.localizedDescription) }
				try? await Task.sleep(for: keyRetryInterval)
			}
		}
	}

	private func open(key: Data, node: NodeInfo) async {
		let transport = makeTransport(key, node)
		let events = transport.events()
		self.transport = transport
		self.key = key
		lastError = nil
		eventLoop = Task { [weak self] in
			for await event in events { self?.handle(event) }
		}
		do {
			try await transport.start()
		} catch {
			guard self.transport === transport else { return }
			await close()
			state = .unavailable(reason: error.localizedDescription)
			return
		}
		guard self.transport === transport else { return }
		state = .starting
		updateConnectedState()
		scheduleBroadcast()
	}

	/// Closes the transport and forgets its connections and the follows it served; keeps every remote node's snapshot,
	/// marked not connected (or iCloud's, where that's newer).
	func close() async {
		eventLoop?.cancel()
		eventLoop = nil
		pendingBroadcast?.cancel()
		pendingBroadcast = nil
		let transport = self.transport
		self.transport = nil
		key = nil
		connectedPeers.removeAll()
		nodeByPeer.removeAll()
		ignoredPeers.removeAll()
		lastSentPayload = nil
		lastBroadcast = nil
		for id in remoteNodes.keys where remoteNodes[id]?.isConnected == true { remoteNodes[id]?.isConnected = false }
		for id in cloudNodes.keys { listCloudSnapshot(of: id) }
		stopServing()
		updateFollowRoutes()
		await transport?.stop()
	}

	/// The transport stopped by itself (its listener or browser failed): report why, and wait to be stopped or restarted.
	func transportStopped() {
		guard transport != nil else { return }
		let reason = lastError ?? "The local network service stopped."
		Task {
			await close()
			if run != nil { state = .unavailable(reason: reason) }
		}
	}
}
