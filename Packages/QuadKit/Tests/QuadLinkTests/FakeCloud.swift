import Foundation
import QuadModels
import Synchronization
@testable import QuadLink

/// Stands in for `SyncEngineNodeCloud`: records starts, stops and publishes, and emits the events a test gives it. With a
/// `hub`, its node-to-node messages go to an in-memory iCloud shared with other fakes (`FakeCloud+Messages.swift`).
final class FakeCloud: NodeCloudTransport {
	struct Published {
		let record: NodeCloudRecord
		let at: ContinuousClock.Instant
	}

	struct State {
		var continuation: AsyncStream<NodeCloudEvent>.Continuation?
		var published: [Published] = []
		var startedNodeIDs: [String] = []
		var stopCount = 0
		var failsToStart = false
		/// How long `start` takes (cut short if its task is cancelled), and how many starts began.
		var startDelay: Duration = .zero
		var startCalls = 0
		var refreshCount = 0
		/// What the server's zone holds: each refresh delivers it as `.received`.
		var zone: [NodeCloudRecord] = []
		/// "started" for each start that finished, "stopped" for each stop, in order.
		var log: [String] = []
		/// Messages saved and deleted since the last send, and how often each call came.
		var staged: [NodeCloudMessage] = []
		var stagedDeletes: [NodeCloudMessage.ID] = []
		var sendCount = 0
		var requestFetchCount = 0
		var transferFetchCount = 0
		/// The node ids whose records `retire(nodeID:)` was asked to delete, and whether it throws.
		var retired: [String] = []
		var failsToRetire = false
	}

	let hub: FakeCloudHub?
	let state = Mutex(State())

	init(hub: FakeCloudHub? = nil) {
		self.hub = hub
		hub?.attach(self)
	}

	var published: [Published] { state.withLock { $0.published } }
	var startedNodeIDs: [String] { state.withLock { $0.startedNodeIDs } }
	var stopCount: Int { state.withLock { $0.stopCount } }
	var startCalls: Int { state.withLock { $0.startCalls } }
	var log: [String] { state.withLock { $0.log } }
	var refreshCount: Int { state.withLock { $0.refreshCount } }
	var zone: [NodeCloudRecord] {
		get { state.withLock { $0.zone } }
		set { state.withLock { $0.zone = newValue } }
	}
	var failsToStart: Bool {
		get { state.withLock { $0.failsToStart } }
		set { state.withLock { $0.failsToStart = newValue } }
	}
	var startDelay: Duration {
		get { state.withLock { $0.startDelay } }
		set { state.withLock { $0.startDelay = newValue } }
	}

	/// The snapshots published, decoded.
	var publishedSnapshots: [NodeSnapshot] { published.compactMap { try? NodeSnapshot.decode($0.record.snapshot) } }

	func events() -> AsyncStream<NodeCloudEvent> {
		AsyncStream { continuation in state.withLock { $0.continuation = continuation } }
	}

	func start(nodeID: String) async throws {
		let delay = state.withLock { state in
			state.startCalls += 1
			return state.startDelay
		}
		try? await Task.sleep(for: delay)
		if failsToStart { throw NodeLinkUnavailable.signIn }
		state.withLock { state in
			state.startedNodeIDs.append(nodeID)
			state.log.append("started")
		}
		hub?.deliver(transfer: false, to: self)
	}

	func publish(_ record: NodeCloudRecord) async {
		state.withLock { $0.published.append(Published(record: record, at: .now)) }
	}

	func refresh() async {
		let zone = state.withLock { state in
			state.refreshCount += 1
			return state.zone
		}
		if !zone.isEmpty { emit(.received(zone)) }
	}

	func stop() async {
		state.withLock { state in
			state.stopCount += 1
			state.log.append("stopped")
		}
	}

	func emit(_ event: NodeCloudEvent) {
		_ = state.withLock { $0.continuation }?.yield(event)
	}

	/// A record of `snapshot` published at `updatedAt`.
	static func record(_ snapshot: NodeSnapshot, updatedAt: Date = LinkSample.start) throws -> NodeCloudRecord {
		NodeCloudRecord(nodeID: snapshot.node.id, updatedAt: updatedAt, snapshot: try snapshot.encoded())
	}
}
