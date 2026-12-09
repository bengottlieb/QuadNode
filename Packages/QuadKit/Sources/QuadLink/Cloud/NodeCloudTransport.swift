import Foundation

/// The iCloud side of `NodeLink`: stores this node's record and delivers every node's, and carries node-to-node
/// messages (docs/protocol.md §8). The app uses `SyncEngineNodeCloud`; tests pass a fake and never touch CloudKit.
public protocol NodeCloudTransport: AnyObject, Sendable {
	/// A fresh subscription to the transport's events.
	func events() -> AsyncStream<NodeCloudEvent>
	/// Starts syncing as node `nodeID` and fetches every node's record (delivered as `.received`) and the requests zone,
	/// never the transfer zone. Throws `NodeLinkUnavailable` when iCloud can't be used now.
	func start(nodeID: String) async throws
	/// Replaces this node's record; it's uploaded soon after.
	func publish(_ record: NodeCloudRecord) async
	/// Fetches every node's changed records now, without waiting for a push; they arrive as `.received`, and the
	/// outcome as `.synced`.
	func refresh() async
	/// Stops syncing: nothing more is uploaded or delivered.
	func stop() async
	/// Deletes the record of node `nodeID` (this node's own previous id, or another node the user forgot; never the running
	/// node's) and sends the delete now. Throws when it couldn't be sent, so it's tried again on a later start.
	func retire(nodeID: String) async throws

	/// Saves (or replaces) these messages of this node; they go up with the next `send()` (or SyncEngine's own batch).
	func save(_ messages: [NodeCloudMessage]) async
	/// Deletes these records; the deletes go up with the next `send()` and aren't lost if the app quits first.
	func delete(_ ids: [NodeCloudMessage.ID]) async
	/// Sends every pending save and delete now.
	func send() async
	/// Fetches the requests zone's changes now, without waiting for a push (`.messages`, `.messagesDeleted`).
	func fetchRequests() async
	/// Fetches the transfer zone's changes now. Only for a node with an open follow through iCloud.
	func fetchTransfers() async
}

public enum NodeCloudEvent: Sendable {
	/// Records fetched from iCloud, this node's own included.
	case received([NodeCloudRecord])
	/// A sync finished; `error` says why it failed, in words for the user, and is nil when it succeeded.
	case synced(error: String?)
	/// Node-to-node records fetched from either zone, this node's own and other nodes' included.
	case messages([NodeCloudMessage])
	/// Node-to-node records deleted from either zone.
	case messagesDeleted([NodeCloudMessage.ID])
	/// Other nodes' records deleted (a node retiring its previous id, or a node forgetting another), by node id.
	case nodesDeleted([String])
}

/// Whether this node's snapshot goes to iCloud and other nodes' come from it.
public enum NodeCloudState: Sendable, Hashable {
	case off
	/// Checking the iCloud account and fetching every node's record.
	case starting
	case on
	/// Sharing is on but iCloud can't be used, for a reason to show the user; retried.
	case unavailable(reason: String)
}
