import Foundation
import Nearby
import QuadModels
import Synchronization
@testable import QuadLink

/// Stands in for a `NearbySession`: records what the link sends, and emits the events a test gives it. With `relay`
/// set, every message sent is handed on (to another link's transport, `LinkedTransports`).
final class FakeTransport: NodeLinkTransport {
	struct Sent {
		let peer: NearbyPeer.ID
		let snapshot: NodeSnapshot
		let at: ContinuousClock.Instant
	}

	struct State {
		var continuation: AsyncStream<NearbyEvent>.Continuation?
		var sent: [Sent] = []
		var messages: [any NearbyMessage] = []
		var relay: (@Sendable (any NearbyMessage) -> Void)?
		var isStarted = false
		var isStopped = false
		var streamEnded = false
	}

	let key: Data
	let failsToStart: Bool
	private let state = Mutex(State())

	init(key: Data, failsToStart: Bool = false) {
		self.key = key
		self.failsToStart = failsToStart
	}

	var sent: [Sent] { state.withLock { $0.sent } }
	var messages: [any NearbyMessage] { state.withLock { $0.messages } }

	func setRelay(_ relay: (@Sendable (any NearbyMessage) -> Void)?) {
		state.withLock { $0.relay = relay }
	}
	var isStarted: Bool { state.withLock { $0.isStarted } }
	var isStopped: Bool { state.withLock { $0.isStopped } }
	var streamEnded: Bool { state.withLock { $0.streamEnded } }

	func events() -> AsyncStream<NearbyEvent> {
		AsyncStream { continuation in
			continuation.onTermination = { [weak self] _ in self?.state.withLock { $0.streamEnded = true } }
			state.withLock { $0.continuation = continuation }
		}
	}

	func start() async throws {
		if failsToStart { throw NearbyError.missingBonjourServices }
		state.withLock { $0.isStarted = true }
	}

	func stop() async {
		state.withLock { $0.isStopped = true }
	}

	func send<Message: NearbyMessage>(_ message: Message, to peer: NearbyPeer) async throws {
		let relay = state.withLock { state in
			state.messages.append(message)
			return state.relay
		}
		relay?(message)
		guard let message = message as? NodeSnapshotMessage, let snapshot = try? NodeSnapshot.decode(message.snapshot) else { return }
		state.withLock { $0.sent.append(Sent(peer: peer.id, snapshot: snapshot, at: .now)) }
	}

	func emit(_ event: NearbyEvent) {
		_ = state.withLock { $0.continuation }?.yield(event)
	}
}

/// Makes a new `FakeTransport` for every opening of the link and keeps them all.
@MainActor final class FakeTransports {
	private(set) var made: [FakeTransport] = []
	var failsToStart = false

	var last: FakeTransport? { made.last }

	func make(key: Data, node: NodeInfo) -> any NodeLinkTransport {
		let transport = FakeTransport(key: key, failsToStart: failsToStart)
		made.append(transport)
		return transport
	}
}
