import Foundation
import Nearby
import Observation
import QuadModels
import QuadSessions

/// This node's live link to the user's other nodes on the local network (Nearby over TLS, keyed by the iCloud account).
/// The app hands it the local snapshot with `publish(_:)` whenever it may have changed; `remoteNodes` keeps the latest
/// snapshot every other node sent. Snapshots stay after a node disconnects, marked not connected.
@MainActor @Observable public final class NodeLink {
	public internal(set) var state: NodeLinkState = .off
	/// Every other node heard from since launch, by node id.
	public internal(set) var remoteNodes: [String: RemoteNode] = [:]
	/// This node, known once the link has started.
	public internal(set) var node: NodeInfo?

	@ObservationIgnored let nodeInfo: @Sendable () -> NodeInfo
	@ObservationIgnored let keys: any NodeLinkKeySource
	@ObservationIgnored let makeTransport: @MainActor (Data, NodeInfo) -> any NodeLinkTransport
	/// The shortest time between two broadcasts.
	@ObservationIgnored let broadcastInterval: Duration
	/// How long to wait before asking for the key again after it couldn't be fetched.
	@ObservationIgnored let keyRetryInterval: Duration

	/// Finds the key, opens the transport, then confirms the key against the account (`runLink()`); nil while off.
	@ObservationIgnored var run: Task<Void, Never>?
	@ObservationIgnored var eventLoop: Task<Void, Never>?
	@ObservationIgnored var transport: (any NodeLinkTransport)?
	/// The key `transport` was opened with.
	@ObservationIgnored var key: Data?
	@ObservationIgnored var lastError: String?
	@ObservationIgnored var connectedPeers: [NearbyPeer.ID: NearbyPeer] = [:]
	/// Which node each peer's snapshots came from.
	@ObservationIgnored var nodeByPeer: [NearbyPeer.ID: String] = [:]

	/// The latest local snapshot and its bytes (see `publish(_:)`), and the bytes last broadcast.
	@ObservationIgnored var localSnapshot: NodeSnapshot?
	@ObservationIgnored var payload: Data?
	@ObservationIgnored var lastSentPayload: Data?
	@ObservationIgnored var lastBroadcast: ContinuousClock.Instant?
	@ObservationIgnored var pendingBroadcast: Task<Void, Never>?

	public init(nodeInfo: @escaping @Sendable () -> NodeInfo, keys: any NodeLinkKeySource, makeTransport: @escaping @MainActor (Data, NodeInfo) -> any NodeLinkTransport = NodeLink.nearbyTransport, broadcastInterval: Duration = .milliseconds(1500), keyRetryInterval: Duration = .seconds(300)) {
		self.nodeInfo = nodeInfo
		self.keys = keys
		self.makeTransport = makeTransport
		self.broadcastInterval = broadcastInterval
		self.keyRetryInterval = keyRetryInterval
	}

	/// The app's link: this installation's node from `identity`, the iCloud account's key, Nearby on the local network.
	public convenience init(identity: NodeIdentityStore, appVersion: String) {
		self.init(nodeInfo: { identity.nodeInfo(appVersion: appVersion) }, keys: ICloudNodeLinkKey())
	}

	/// Starts sharing; does nothing while already started (including while unavailable).
	public func start() {
		guard run == nil else { return }
		state = .starting
		run = Task { [weak self] in await self?.runLink() }
	}

	/// Stops sharing and closes every connection. Remote nodes stay, marked not connected.
	public func stop() async {
		run?.cancel()
		run = nil
		state = .off
		await close()
	}

	public func restart() async {
		await stop()
		start()
	}

	/// Other nodes for display: connected ones first, then by name.
	public var sortedRemoteNodes: [RemoteNode] {
		remoteNodes.values.sorted { lhs, rhs in
			lhs.isConnected != rhs.isConnected ? lhs.isConnected : (lhs.snapshot.node.name, lhs.id) < (rhs.snapshot.node.name, rhs.id)
		}
	}

	func updateConnectedState() {
		if transport != nil, state.isOn || state == .starting { state = .on(connectedNodes: connectedPeers.count) }
	}
}
