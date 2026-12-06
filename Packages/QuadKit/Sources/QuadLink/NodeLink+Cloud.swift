import Foundation
import QuadModels

/// Starting and stopping the iCloud side: the wide-area complement to Nearby. It carries each node's projects and
/// sessions with their status at a coarse cadence (Nearby carries live status; publishing: `NodeLink+CloudPublishing`).
/// Other nodes' records arrive when CloudKit pushes a change (or the app comes to the front) and, since a push can be
/// missed (CloudKit doesn't push a change to the Mac that made it, so two instances on one Mac never get one), the zone's
/// changes are also fetched every `cloudInterval`, which also finds a node that first appears while running.
extension NodeLink {
	/// Five minutes: often enough that a Mac away from this one shows roughly current sessions, rare enough that a busy
	/// node costs CloudKit a few saves and fetches an hour.
	public static let defaultCloudInterval: Duration = .seconds(300)
	/// Thirty seconds: the status monitor's first readings and project lookups settle within it after launch.
	public static let defaultCloudSettleDelay: Duration = .seconds(30)

	/// Starts the iCloud side, if there is one and it isn't running; retries every `keyRetryInterval` while iCloud can't be
	/// used.
	func startCloud(node: NodeInfo) {
		guard let cloud, cloudRun == nil else { return }
		cloudState = .starting
		let events = cloud.events()
		let retryInterval = keyRetryInterval
		cloudEventLoop = Task { [weak self] in
			for await event in events { self?.handle(event) }
		}
		cloudRun = Task { [weak self] in
			while !Task.isCancelled {
				do {
					try await cloud.start(nodeID: node.id)
					guard !Task.isCancelled else { return }
					self?.cloudStarted()
					await self?.retirePreviousNode(cloud)
					return
				} catch {
					guard !Task.isCancelled else { return }
					self?.cloudState = .unavailable(reason: error.localizedDescription)
					try? await Task.sleep(for: retryInterval)
				}
			}
		}
	}

	/// The first publish after starting always goes up, whatever was published before, once `cloudSettleDelay` has passed.
	private func cloudStarted() {
		isCloudStarted = true
		cloudState = .on
		lastCloudPayload = nil
		lastCloudPublish = nil
		scheduleCloudPublish(after: cloudSettleDelay)
		startCloudRefreshes()
		startCloudLoop()
		if cloudLink.operations != nil { requestCloudSend() }
		updateFollowRoutes()
	}

	/// Fetches every node's changed records every `cloudInterval` until the iCloud side stops; republishes an unchanged
	/// snapshot once `cloudKeepAlive` has passed since the last publish, so other nodes know this one is up.
	private func startCloudRefreshes() {
		guard let cloud else { return }
		let interval = cloudInterval
		cloudRefreshLoop = Task { [weak self] in
			while !Task.isCancelled {
				do { try await Task.sleep(for: interval) } catch { return }
				guard self != nil else { return }
				await cloud.refresh()
				guard let self else { return }
				if let last = lastCloudPublish, ContinuousClock.now - last >= cloudKeepAlive, pendingCloudPublish == nil { await publishToCloud(force: true) }
				updateFollowRoutes()
			}
		}
	}

	/// Turns the iCloud side off at once, so sharing turned back on meanwhile starts afresh, and returns its start, which
	/// may still be running. Snapshots it delivered stay listed.
	func resetCloud() -> Task<Void, Never>? {
		let run = cloudRun
		cloudRun = nil
		run?.cancel()
		cloudEventLoop?.cancel()
		cloudEventLoop = nil
		cloudRefreshLoop?.cancel()
		cloudRefreshLoop = nil
		pendingCloudPublish?.cancel()
		pendingCloudPublish = nil
		isCloudStarted = false
		cloudState = .off
		return run
	}

	/// Stops the transport once `start` has given up, unless sharing was turned back on meanwhile (the transport is then
	/// that start's).
	func stopCloud(after start: Task<Void, Never>?) async {
		await start?.value
		guard cloudRun == nil else { return }
		await cloud?.stop()
	}
}
