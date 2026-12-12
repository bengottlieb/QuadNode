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
	public internal(set) var remoteNodes: [String: RemoteNode] = [:] {
		didSet { scheduleNodeCacheSave() }
	}
	/// This node, known once the link has started.
	public internal(set) var node: NodeInfo?
	/// The iCloud side's state; `.off` without `cloud`.
	public internal(set) var cloudState: NodeCloudState = .off
	/// This Mac's power as it publishes it (`NodeLink+Power.swift`); nil while off or without a power monitor.
	public internal(set) var power: NodePower?
	/// This Mac's bucketed CPU and memory load as it publishes it (`NodeLink+Power.swift`); nil while off, without a
	/// power monitor, or before its second sample.
	public internal(set) var load: NodeLoad?
	/// The other nodes' transcripts this node follows, and how far (`NodeLink+Following.swift`).
	public internal(set) var followedTranscripts: [TranscriptFollowKey: FollowedTranscript] = [:]
	/// Where followed transcripts are kept; without it, this node follows nothing.
	@ObservationIgnored public let mirror: TranscriptMirror?
	/// The transcript file of the session a follow marker asks for (`sessionID`: `NodeSession.id`, in one of the marker's
	/// `formats`), for nodes following it; set by the app, called on every marker. Nil (or nil for a session) answers a
	/// follow with `TranscriptUnavailable` (`NodeLink+Serving.swift`).
	@ObservationIgnored public var transcriptLocator: (@MainActor (TranscriptFollow) -> URL?)?
	/// Control (docs/protocol.md §7), as a follower: the latest live state of each followed session, and the commands
	/// sent to owners with where each stands (`NodeLink+Commands.swift`).
	public internal(set) var liveStates: [TranscriptFollowKey: SessionLiveState] = [:]
	public internal(set) var sentCommands: [UUID: SentCommand] = [:]
	/// As owner: whether other nodes may control this node's hosted sessions (the app sets it from Settings), and the
	/// hosted session running a session this node publishes, by `NodeSession.id`; set by the app (`NodeLink+Control.swift`).
	public var allowsRemoteControl = false
	/// This node's colour, stamped into every snapshot it publishes (`NodeLink+Publishing.swift`); set by the app from
	/// Settings. Changing it republishes the latest snapshot.
	public var color: NodeColor? {
		didSet {
			guard color != oldValue, var snapshot = localSnapshot else { return }
			snapshot.generatedAt = .now
			publish(snapshot)
		}
	}
	@ObservationIgnored public var controllableSession: (@MainActor (String) -> (any ControllableSession)?)?
	/// As owner, for a session another app has open here: whether another node's `takeOverPrompt` or `takeOver` may
	/// continue it in QuadNode (nil when that doesn't apply), and doing so, then sending the prompt if there is one; set by the app on macOS
	/// (`NodeLink+TakeOver.swift`).
	@ObservationIgnored public var takeOverAvailability: (@MainActor (String) -> SessionTakeOver?)?
	@ObservationIgnored public var takeOverSession: (@MainActor (_ sessionID: String, _ prompt: String?, _ answering: String?) async -> SessionCommandResult.Outcome)?
	/// For a session another app has open here that waits on an AskUserQuestion: that call's tool_use id when a takeover
	/// answering it is allowed although `takeOverAvailability` says blocked (`SessionLiveState.questionTakeOver`).
	@ObservationIgnored public var questionTakeOver: (@MainActor (String) -> String?)?
	/// As owner, for a hosted session: its last prompt the session guard refused because another app continued it
	/// (`SessionLiveState.continuedElsewhere`), and catching it up for another node's `reload`; set by the app on macOS
	/// (`NodeLink+Reload.swift`).
	@ObservationIgnored public var continuedElsewhere: (@MainActor (String) -> SessionLiveState.ContinuedElsewhere?)?
	@ObservationIgnored public var reloadSession: (@MainActor (_ sessionID: String) async -> SessionCommandResult.Outcome)?
	/// Moving sessions between nodes (docs/protocol.md §9, `NodeLink+Move.swift`): the app's side as a session's
	/// owner and as the receiver, set by the app on macOS; the moves this node receives, by move id, and its sessions
	/// moving away, by session id.
	@ObservationIgnored public var moveOwner: (any SessionMoveOwner)?
	@ObservationIgnored public var moveReceiver: (any SessionMoveReceiver)?
	public internal(set) var incomingMoves: [UUID: IncomingMove] = [:]
	public internal(set) var outgoingMoves: [String: OutgoingMove] = [:]

	@ObservationIgnored let nodeInfo: @Sendable () -> NodeInfo
	/// This node's previous id and forgetting it once its record is deleted (`NodeLink+Retirement.swift`); both run off
	/// the main actor.
	@ObservationIgnored let previousNodeID: @Sendable () -> String?
	@ObservationIgnored let forgetPreviousNodeID: @Sendable () -> Void
	/// That previous id, never listed, and whether its record was deleted since launch.
	@ObservationIgnored var retiredNodeID: String?
	@ObservationIgnored var isRetiredNodeDeleted = false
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
	/// The longest time between two iCloud publishes even when nothing changed, so other nodes can tell this one is up
	/// (`NodeLink+Routing.swift`).
	@ObservationIgnored let cloudKeepAlive: Duration
	/// This Mac's power source and sleep/wake, and the keep-awake assertion held while sharing on AC power.
	@ObservationIgnored let powerMonitor: (any NodePowerMonitor)?
	@ObservationIgnored let keepAwake: NodeKeepAwake?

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
	/// Test instances on other Macs, never listed (`NodeLink+TestInstances.swift`): their node ids, and the peers they
	/// connected as, which don't count as connected Macs.
	@ObservationIgnored var ignoredNodeIDs: Set<String> = []
	@ObservationIgnored var ignoredPeers: Set<NearbyPeer.ID> = []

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

	/// Follows `powerMonitor` while sharing is on; the latest source and when this Mac went to sleep.
	@ObservationIgnored var powerLoop: Task<Void, Never>?
	@ObservationIgnored var powerSource: PowerSource?
	@ObservationIgnored var asleepSince: Date?

	/// Following: the settings, how many views follow each transcript, the heartbeat, the mirror's queue of operations
	/// (one at a time), and the follows this node serves as owner.
	@ObservationIgnored let followSettings: FollowSettings
	@ObservationIgnored var followCounts: [TranscriptFollowKey: Int] = [:]
	@ObservationIgnored var followHeartbeat: Task<Void, Never>?
	@ObservationIgnored var mirrorQueue: Task<Void, Never>?
	@ObservationIgnored var servedFollows: [ServedFollow.Key: ServedFollow] = [:]
	@ObservationIgnored var servedGeneration = 0
	/// Following and control through iCloud (docs/protocol.md §8).
	@ObservationIgnored var cloudLink = CloudLinkState()
	/// The sessions with a served follow (observed by the live-state watch), and the owner's control bookkeeping.
	var servedSessions: Set<String> = []
	@ObservationIgnored var control = OwnerControl()
	@ObservationIgnored var moves = MoveBook()
	/// The other nodes as last known, listed at launch and saved on change (`NodeLink+NodeCache.swift`).
	@ObservationIgnored let nodeCache: RemoteNodeCache?
	@ObservationIgnored var isNodeCacheLoaded = false
	@ObservationIgnored var nodeCacheSave: Task<Void, Never>?

	public init(nodeInfo: @escaping @Sendable () -> NodeInfo, keys: any NodeLinkKeySource, makeTransport: @escaping @MainActor (Data, NodeInfo) -> any NodeLinkTransport = NodeLink.nearbyTransport, cloud: (any NodeCloudTransport)? = nil, broadcastInterval: Duration = .milliseconds(1500), cloudInterval: Duration = NodeLink.defaultCloudInterval, cloudSettleDelay: Duration = NodeLink.defaultCloudSettleDelay, cloudKeepAlive: Duration = NodeLink.defaultCloudKeepAlive, keyRetryInterval: Duration = .seconds(300), powerMonitor: (any NodePowerMonitor)? = nil, sleepAssertion: (any IdleSleepAssertion)? = nil, mirror: TranscriptMirror? = nil, followSettings: FollowSettings = FollowSettings(), previousNodeID: @escaping @Sendable () -> String? = { nil }, forgetPreviousNodeID: @escaping @Sendable () -> Void = {}, nodeCache: RemoteNodeCache? = nil) {
		self.nodeInfo = nodeInfo
		self.nodeCache = nodeCache
		self.previousNodeID = previousNodeID
		self.forgetPreviousNodeID = forgetPreviousNodeID
		self.keys = keys
		self.makeTransport = makeTransport
		self.cloud = cloud
		self.broadcastInterval = broadcastInterval
		self.cloudInterval = cloudInterval
		self.cloudSettleDelay = cloudSettleDelay
		self.cloudKeepAlive = cloudKeepAlive
		self.keyRetryInterval = keyRetryInterval
		self.powerMonitor = powerMonitor
		self.keepAwake = sleepAssertion.map(NodeKeepAwake.init)
		self.mirror = mirror
		self.followSettings = followSettings
	}

	/// The app's link: this installation's node from `identity` (and its previous id to retire), the iCloud account's key, Nearby on the local network,
	/// and SyncEngine for iCloud (its files in `identity`'s folder when that isn't the default one, so a second instance
	/// on one Mac keeps its own); followed transcripts in that folder's `TranscriptMirrors` and the other nodes as last known
	/// in its `RemoteNodes.json`; on macOS, the Mac's power and
	/// the keep-awake assertion too. Without `nearby` the local network is never opened (checking the iCloud route); without
	/// `cloud` there is no iCloud side.
	public convenience init(identity: NodeIdentityStore, appVersion: String, nearby: Bool = true, cloud: Bool = true) {
		let folder = identity.fileURL.deletingLastPathComponent()
		let directory = folder.standardizedFileURL == NodeIdentityStore.defaultDirectory.standardizedFileURL ? nil : folder.appending(path: "SyncEngine")
		let mirror = TranscriptMirror(directory: folder.appending(path: "TranscriptMirrors", directoryHint: .isDirectory))
		self.init(nodeInfo: { identity.nodeInfo(appVersion: appVersion) }, keys: ICloudNodeLinkKey(), makeTransport: nearby ? NodeLink.nearbyTransport : NodeLink.noNearbyTransport, cloud: cloud ? SyncEngineNodeCloud(directory: directory) : nil, powerMonitor: NodeLink.systemPowerMonitor, sleepAssertion: ProcessActivitySleepAssertion(), mirror: mirror, previousNodeID: identity.previousID, forgetPreviousNodeID: identity.forgetPreviousID, nodeCache: RemoteNodeCache(directory: folder))
	}

	/// Starts sharing (and keeping this Mac awake on AC power); does nothing while already started (including while unavailable).
	public func start() {
		guard run == nil else { return }
		state = .starting
		run = Task { [weak self] in await self?.runLink() }
		startPower()
		pruneMirror()
		removeLeftoverMoveParts()
	}

	/// Stops sharing, closes every connection, stops the iCloud side and lets this Mac idle-sleep again. Remote nodes stay, marked not connected.
	public func stop() async {
		run?.cancel()
		run = nil
		state = .off
		stopPower()
		let cloudWork = endCloudLink()
		let cloudStart = resetCloud()
		await close()
		await cloudWork?.value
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

	/// Other nodes for display (those `RemoteNode.isListed`): connected ones first, then by name.
	public var sortedRemoteNodes: [RemoteNode] {
		remoteNodes.values.filter { $0.isListed() }.sorted { lhs, rhs in
			lhs.isConnected != rhs.isConnected ? lhs.isConnected : (lhs.snapshot.node.name, lhs.id) < (rhs.snapshot.node.name, rhs.id)
		}
	}

	func updateConnectedState() {
		let macs = connectedPeers.keys.count { peer in !ignoredPeers.contains(peer) && nodeByPeer[peer].flatMap { remoteNodes[$0]?.snapshot.node.isRemoteClient } != true }
		// Remote clients (iPhones, iPads) and test instances on other Macs aren't Macs here: they're left out. Assigned only on change, as every snapshot calls this.
		if transport != nil, state.isOn || state == .starting, state != .on(connectedNodes: macs) { state = .on(connectedNodes: macs) }
	}
}
