import CloudKit
import Foundation
import Synchronization
@preconcurrency import SyncEngine

/// The app's `NodeCloudTransport`: every node's `NodeCloudRecord` in the `NodeSnapshots` zone of the user's private
/// database, synced by SyncEngine (CKSyncEngine, which also fetches when CloudKit pushes a change). Uploads go through
/// SyncEngine's batching on top of `NodeLink`'s own throttle. Each start fetches every record afresh (snapshots aren't
/// kept across launches, as with Nearby); stopping turns SyncEngine's automatic syncing off. Needs the iCloud/CloudKit
/// and push entitlements.
public final class SyncEngineNodeCloud: NodeCloudTransport {
	/// Seconds SyncEngine collects upload requests before syncing (`Configuration.syncBatchInterval`).
	static let syncBatchInterval: TimeInterval = 30

	let containerIdentifier: String
	/// Where SyncEngine keeps its files; nil for its default (Application Support/<bundle id>/SyncEngine).
	let directory: URL?
	private let source = NodeCloudDataSource()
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
			await engine.setConfiguration(configuration(automaticallySync: true))
			isConfigured.withLock { $0 = true }
			// Saving a zone that exists changes nothing; the first node to start creates it.
			await engine.createZone(id: NodeCloudRecord.zoneID)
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

	/// Fetches the records by id. (A sync wouldn't do: CKSyncEngine's `fetchChanges()` only reaches the server when a push
	/// or the app coming to the front has told it something changed.)
	public func refresh(nodeIDs: [String]) async {
		guard !nodeIDs.isEmpty else { return }
		do {
			try await SyncEngine.instance.fetchRecords(withIDs: nodeIDs.map(NodeCloudRecord.recordID(nodeID:)))
			await source.syncCompleted(withError: nil)
		} catch {
			await source.syncCompleted(withError: error)
		}
	}

	public func stop() async {
		source.end()
		guard isConfigured.withLock({ $0 }) else { return }
		await SyncEngine.instance.setConfiguration(configuration(automaticallySync: false))
	}

	private func configuration(automaticallySync: Bool) -> SyncEngine.Configuration {
		var configuration = SyncEngine.Configuration()
		configuration.identifier = containerIdentifier
		configuration.automaticallySync = automaticallySync
		configuration.syncBatchInterval = Self.syncBatchInterval
		if let directory {
			configuration.stateDirectory = directory
			configuration.storageDirectory = directory
		}
		return configuration
	}
}
