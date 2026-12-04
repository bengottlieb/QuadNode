import Foundation
import Nearby
import Observation
import QuadModels
import QuadSessions

/// This node's live link to the user's other nodes on the local network (Nearby over TLS, keyed by the iCloud account),
/// and, through `cloud`, its record in the user's private iCloud database, published every few minutes at most.
/// The app hands it the local snapshot with `publish(_:)` whenever it may have changed; `remoteNodes` keeps the latest
/// snapshot every other node sent by either path. Snapshots stay after a node disconnects, marked not connected.
@MainActor @Observable public final class NodeLink {
	public internal(set) var state: NodeLinkState = .off
	/// Every other node heard from since launch, by node id.
	public internal(set) var remoteNodes: [String: RemoteNode] = [:]
	/// This node, known once the link has started.
	public internal(set) var node: NodeInfo?
	/// The iCloud side's state; `.off` without `cloud`.
	public internal(set) var cloudState: NodeCloudState = .off

	@ObservationIgnored let nodeInfo: @Sendable () -> NodeInfo
	@ObservationIgnored let keys: any NodeLinkKeySource
	@ObservationIgnored let makeTransport: @MainActor (Data, NodeInfo) -> any NodeLinkTransport
	/// The shortest time between two broadcasts.
	@ObservationIgnored let broadcastInterval: Duration
	/// How long to wait before asking for the key again after it couldn't be fetched (and before retrying iCloud).
	@ObservationIgnored let keyRetryInterval: Duration
	@ObservationIgnored let cloud: (any NodeCloudTransport)?
	/// The shortest time between two iCloud publishes, and how often other nodes' records are fetched without waiting for
	/// a push (`NodeLink+Cloud.swift`, `NodeLink+CloudPublishing.swift`).
	@ObservationIgnored let cloudInterval: Duration
	/// How long the first iCloud publish after starting waits, so it carries settled statuses rather than launch-time ones.
	@ObservationIgnored let cloudSettleDelay: Duration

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

	/// The iCloud side: its start (and retries), its events, and whether it has started.
	@ObservationIgnored var cloudRun: Task<Void, Never>?
	@ObservationIgnored var cloudEventLoop: Task<Void, Never>?
	@ObservationIgnored var cloudRefreshLoop: Task<Void, Never>?
	@ObservationIgnored var isCloudStarted = false
	/// The newest snapshot iCloud delivered per node, listed in `remoteNodes` unless Nearby has a live or newer one.
	@ObservationIgnored var cloudNodes: [String: RemoteNode] = [:]
	/// The bytes last published to iCloud, when, and the publish waiting for the interval to pass.
	@ObservationIgnored var lastCloudPayload: Data?
	@ObservationIgnored var lastCloudPublish: ContinuousClock.Instant?
	@ObservationIgnored var pendingCloudPublish: Task<Void, Never>?

	public init(nodeInfo: @escaping @Sendable () -> NodeInfo, keys: any NodeLinkKeySource, makeTransport: @escaping @MainActor (Data, NodeInfo) -> any NodeLinkTransport = NodeLink.nearbyTransport, cloud: (any NodeCloudTransport)? = nil, broadcastInterval: Duration = .milliseconds(1500), cloudInterval: Duration = NodeLink.defaultCloudInterval, cloudSettleDelay: Duration = NodeLink.defaultCloudSettleDelay, keyRetryInterval: Duration = .seconds(300)) {
		self.nodeInfo = nodeInfo
		self.keys = keys
		self.makeTransport = makeTransport
		self.cloud = cloud
		self.broadcastInterval = broadcastInterval
		self.cloudInterval = cloudInterval
		self.cloudSettleDelay = cloudSettleDelay
		self.keyRetryInterval = keyRetryInterval
	}

	/// The app's link: this installation's node from `identity`, the iCloud account's key, Nearby on the local network,
	/// and SyncEngine for iCloud (its files in `identity`'s folder when that isn't the default one, so a second instance
	/// on one Mac keeps its own).
	public convenience init(identity: NodeIdentityStore, appVersion: String) {
		let folder = identity.fileURL.deletingLastPathComponent()
		let directory = folder.standardizedFileURL == NodeIdentityStore.defaultDirectory.standardizedFileURL ? nil : folder.appending(path: "SyncEngine")
		self.init(nodeInfo: { identity.nodeInfo(appVersion: appVersion) }, keys: ICloudNodeLinkKey(), cloud: SyncEngineNodeCloud(directory: directory))
	}

	/// Starts sharing; does nothing while already started (including while unavailable).
	public func start() {
		guard run == nil else { return }
		state = .starting
		run = Task { [weak self] in await self?.runLink() }
	}

	/// Stops sharing, closes every connection and stops the iCloud side. Remote nodes stay, marked not connected.
	public func stop() async {
		run?.cancel()
		run = nil
		state = .off
		let cloudStart = resetCloud()
		await close()
		await stopCloud(after: cloudStart)
	}

	public func restart() async {
		await stop()
		start()
	}

	/// Whether the app should hand this link snapshots: the local network or iCloud is running.
	public var isPublishing: Bool {
		state.isOn || isCloudStarted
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
