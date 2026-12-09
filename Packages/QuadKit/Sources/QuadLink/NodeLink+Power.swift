import Foundation
import QuadModels

/// This Mac's power while sharing is on: it's kept from idle-sleeping on AC power (`NodeKeepAwake`), and its power and
/// bucketed load go into the published snapshot (`power` and `load`, which the app's snapshot builder reads). A change of
/// source or load republishes at the
/// usual cadence; going to sleep and waking publish at once, bypassing both intervals (best effort: the Mac may sleep
/// before a send completes).
extension NodeLink {
	func startPower() {
		guard let powerMonitor, powerLoop == nil else { return }
		let events = powerMonitor.events()
		powerLoop = Task { [weak self] in
			for await event in events { self?.handle(event) }
		}
	}

	/// Releases the keep-awake assertion and forgets the power state.
	func stopPower() {
		powerLoop?.cancel()
		powerLoop = nil
		powerSource = nil
		asleepSince = nil
		power = nil
		load = nil
		keepAwake?.update(isSharing: false, source: .ac)
	}

	func handle(_ event: NodePowerEvent) {
		guard powerLoop != nil else { return }
		switch event {
		case .source(let source): powerSource = source
		case .willSleep: asleepSince = .now
		case .didWake: asleepSince = nil
		case .load(let newLoad):
			load = newLoad
			republishPower(immediately: false)
			return
		}
		let source = powerSource ?? .ac
		keepAwake?.update(isSharing: true, source: source)
		power = NodePower(source: source.rawValue, isKeptAwake: keepAwake?.isHeld ?? false, asleepSince: asleepSince)
		republishPower(immediately: event == .willSleep || event == .didWake)
	}

	/// The latest snapshot with the current power, once the app has handed one over.
	private func republishPower(immediately: Bool) {
		guard var snapshot = localSnapshot else { return }
		snapshot.power = power
		snapshot.load = load
		snapshot.generatedAt = .now
		if immediately { publishNow(snapshot) } else { publish(snapshot) }
	}

	/// `publish(_:)` without waiting for either interval: broadcasts now and publishes to iCloud now, in place of any
	/// pending send. The normal cadence carries on from these sends.
	func publishNow(_ snapshot: NodeSnapshot) {
		guard let data = try? snapshot.encodedForNearby() else { return }
		localSnapshot = snapshot
		payload = data
		pendingBroadcast?.cancel()
		pendingBroadcast = transport == nil ? nil : Task { [weak self] in await self?.broadcast() }
		pendingCloudPublish?.cancel()
		pendingCloudPublish = isCloudStarted ? Task { [weak self] in await self?.publishToCloud() } : nil
	}
}
