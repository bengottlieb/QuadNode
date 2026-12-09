import Foundation
#if os(macOS)
import AppKit
import IOKit.ps
#endif

extension NodeLink {
	/// This platform's power monitor: `MacPowerMonitor` on macOS, none elsewhere.
	public static var systemPowerMonitor: (any NodePowerMonitor)? {
		#if os(macOS)
			MacPowerMonitor()
		#else
			nil
		#endif
	}
}

#if os(macOS)
	/// This Mac's power: the providing source from IOKit, read every `pollInterval` (reported when it changes), and
	/// `NSWorkspace`'s will-sleep and did-wake notifications; and its load (`MacLoadSampler`), sampled on the same poll and
	/// reported when the bucketed figure changes (from the second poll on: CPU use needs two tick readings).
	public struct MacPowerMonitor: NodePowerMonitor {
		public var pollInterval: Duration

		public init(pollInterval: Duration = .seconds(30)) {
			self.pollInterval = pollInterval
		}

		public func events() -> AsyncStream<NodePowerEvent> {
			AsyncStream { continuation in
				let interval = pollInterval
				let polling = Task {
					var last: PowerSource?
					var sampler = MacLoadSampler()
					while !Task.isCancelled {
						let source = Self.currentSource()
						if source != last { continuation.yield(.source(source)) }
						last = source
						let previousLoad = sampler.published
						if let load = sampler.sample(), load != previousLoad { continuation.yield(.load(load)) }
						try? await Task.sleep(for: interval)
					}
				}
				let sleeping = Task { @MainActor in
					for await _ in NSWorkspace.shared.notificationCenter.notifications(named: NSWorkspace.willSleepNotification) { continuation.yield(.willSleep) }
				}
				let waking = Task { @MainActor in
					for await _ in NSWorkspace.shared.notificationCenter.notifications(named: NSWorkspace.didWakeNotification) { continuation.yield(.didWake) }
				}
				continuation.onTermination = { _ in
					polling.cancel()
					sleeping.cancel()
					waking.cancel()
				}
			}
		}

		/// Battery when the providing source is the battery; AC otherwise, including a Mac with no battery.
		static func currentSource() -> PowerSource {
			guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(), let type = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() else { return .ac }
			return type as String == kIOPSBatteryPowerValue ? .battery : .ac
		}
	}
#endif
