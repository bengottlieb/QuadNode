import Foundation
import QuadModels
import Synchronization
@testable import QuadLink

/// Stands in for `MacPowerMonitor`: emits the events a test gives it.
final class FakePowerMonitor: NodePowerMonitor {
	private let continuation = Mutex<AsyncStream<NodePowerEvent>.Continuation?>(nil)

	func events() -> AsyncStream<NodePowerEvent> {
		AsyncStream { continuation in self.continuation.withLock { $0 = continuation } }
	}

	var isListening: Bool { continuation.withLock { $0 != nil } }

	func emit(_ event: NodePowerEvent) {
		_ = continuation.withLock { $0 }?.yield(event)
	}
}

/// Stands in for `ProcessActivitySleepAssertion`: records begins and ends, never takes a real assertion.
@MainActor final class FakeSleepAssertion: IdleSleepAssertion {
	private(set) var log: [String] = []
	private(set) var isHeld = false

	func begin() {
		log.append("begin")
		isHeld = true
	}

	func end() {
		log.append("end")
		isHeld = false
	}
}
