import CloudKit
import Foundation
import Synchronization
@preconcurrency import SyncEngine

/// The app's `NodeCloudTransport`: every node's `NodeCloudRecord` in the `NodeSnapshots` zone of the user's private
/// database, and node-to-node messages in `NodeRequests` and `TranscriptTransfer` (docs/protocol.md §8), synced by
/// SyncEngine (CKSyncEngine, which also fetches when CloudKit pushes a change). `TranscriptTransfer` is in SyncEngine's
/// `excludedZoneIDs`, so no sync or push fetches it: only `fetchTransfers()` does. Snapshot uploads go through
/// SyncEngine's batching on top of `NodeLink`'s own throttle; messages go up with `send()`. Each start fetches every
/// record afresh (snapshots aren't kept across launches, as with Nearby); stopping turns SyncEngine off. Needs the
/// iCloud/CloudKit and push entitlements.
public final class SyncEngineNodeCloud: NodeCloudTransport {
	/// Seconds SyncEngine collects upload requests before syncing (`Configuration.syncBatchInterval`).
	static let syncBatchInterval: TimeInterval = 30

	let containerIdentifier: String
	/// Where SyncEngine keeps its files; nil for its default (Application Support/<bundle id>/SyncEngine).
	let directory: URL?
	let source = NodeCloudDataSource()
	private let isConfigured = Mutex(false)

	public init(containerIdentifier: String = ICloudNodeLinkKey.defaultContainer, directory: URL? = nil) {
		self.containerIdentifier = containerIdentifier
		self.directory = directory
	}

	public func events() -> AsyncStream<NodeCloudEvent> {
		source.events()
	}

	public func start(nodeID: String) async throws {
		do {
			try NodeLinkUnavailable.check(await CKContainer(identifier: containerIdentifier).accountStatus())
			let engine = SyncEngine.instance
			source.begin(nodeID: nodeID)
			await engine.setDataSource(source)
			await engine.setConfiguration(configuration())
			await engine.setEnabled(true)
			isConfigured.withLock { $0 = true }
			// Saving a zone that exists changes nothing; the first node to start creates them.
			for zone in [NodeCloudRecord.zoneID, NodeCloudMessage.requestZoneID, NodeCloudMessage.transferZoneID] {
				await engine.createZone(id: zone)
			}
			try await engine.sync(full: true)
		} catch let error as NodeLinkUnavailable {
			throw error
		} catch {
			throw NodeLinkUnavailable(cloudKitError: error)
		}
	}

	public func publish(_ record: NodeCloudRecord) async {
		source.setPending(record)
		SyncEngine.instance.reportedSync()
	}

	/// Fetches the zone straight from the server. (A sync wouldn't do: CKSyncEngine's `fetchChanges()` only reaches the
	/// server when a push or the app coming to the front has told it something changed.) Each start's full sync resets the
	/// zone's change token, so the first refresh after a start fetches the whole zone.
	public func refresh() async {
		do {
			try await SyncEngine.instance.fetchZoneChanges(in: [NodeCloudRecord.zoneID])
			await source.syncCompleted(withError: nil)
		} catch {
			await source.syncCompleted(withError: error)
		}
	}

	/// Queues the delete in SyncEngine's persisted queue, which keeps it (and resends it with every sync) until the server
	/// confirms it, then syncs. Throws when that sync fails.
	public func retire(nodeID: String) async throws {
		guard nodeID != source.state.withLock(\.nodeID) else { return }
		await SyncEngine.instance.deleteItems(ids: [NodeCloudRecord.recordID(nodeID: nodeID)])
		try await SyncEngine.instance.sync()
	}

	public func stop() async {
		source.end()
		guard isConfigured.withLock({ $0 }) else { return }
		await SyncEngine.instance.setEnabled(false)
	}

	private func configuration() -> SyncEngine.Configuration {
		var configuration = SyncEngine.Configuration()
		configuration.identifier = containerIdentifier
		configuration.syncBatchInterval = Self.syncBatchInterval
		// Transcript chunks are fetched only on demand, by a node following a session through iCloud.
		configuration.excludedZoneIDs = [NodeCloudMessage.transferZoneID]
		if let directory {
			configuration.stateDirectory = directory
			configuration.storageDirectory = directory
		}
		return configuration
	}
}
