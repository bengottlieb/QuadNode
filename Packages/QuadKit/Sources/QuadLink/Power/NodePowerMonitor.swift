import Foundation
import QuadModels

/// What this Mac runs on. A Mac with no battery, or one whose source can't be read, counts as AC.
public enum PowerSource: String, Sendable, Hashable {
	case ac
	case battery
}

/// A change in this Mac's power: its source (the first reading, then each change), going to sleep, waking up; and a
/// change in its bucketed load (`NodeLoad`), sampled on the same poll.
public enum NodePowerEvent: Sendable, Hashable {
	case source(PowerSource)
	case willSleep
	case didWake
	case load(NodeLoad)
}

/// The test seam over this Mac's power source and sleep notifications (`MacPowerMonitor`).
public protocol NodePowerMonitor: Sendable {
	/// Events until the stream is dropped; starts with the current source.
	func events() -> AsyncStream<NodePowerEvent>
}

/// The test seam over the idle-system-sleep assertion (`ProcessActivitySleepAssertion`).
@MainActor public protocol IdleSleepAssertion: AnyObject {
	func begin()
	func end()
}

/// Keeps this Mac from idle-sleeping while sharing is on and it's on AC power, so other Macs can reach it; releases the
/// assertion as soon as either stops. Display sleep and screen lock are untouched.
@MainActor final class NodeKeepAwake {
	private(set) var isHeld = false
	private let assertion: any IdleSleepAssertion

	init(assertion: any IdleSleepAssertion) {
		self.assertion = assertion
	}

	func update(isSharing: Bool, source: PowerSource) {
		let shouldHold = isSharing && source == .ac
		guard shouldHold != isHeld else { return }
		isHeld = shouldHold
		if shouldHold { assertion.begin() } else { assertion.end() }
	}
}

/// The real assertion: a `ProcessInfo` activity that disables idle system sleep only (it shows in `pmset -g assertions`).
@MainActor public final class ProcessActivitySleepAssertion: IdleSleepAssertion {
	public static let reason = "Sharing sessions with your other Macs"
	private var activity: (any NSObjectProtocol)?

	public init() {}

	public func begin() {
		guard activity == nil else { return }
		activity = ProcessInfo.processInfo.beginActivity(options: .idleSystemSleepDisabled, reason: Self.reason)
	}

	public func end() {
		if let activity { ProcessInfo.processInfo.endActivity(activity) }
		activity = nil
	}
}
