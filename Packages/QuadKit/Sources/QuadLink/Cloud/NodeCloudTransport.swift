import Foundation

/// The iCloud side of `NodeLink`: stores this node's record and delivers every node's. The app uses
/// `SyncEngineNodeCloud`; tests pass a fake and never touch CloudKit.
public protocol NodeCloudTransport: AnyObject, Sendable {
	/// A fresh subscription to the transport's events.
	func events() -> AsyncStream<NodeCloudEvent>
	/// Starts syncing as node `nodeID` and fetches every node's record (delivered as `.received`). Throws
	/// `NodeLinkUnavailable` when iCloud can't be used now.
	func start(nodeID: String) async throws
	/// Replaces this node's record; it's uploaded soon after.
	func publish(_ record: NodeCloudRecord) async
	/// Fetches every node's changed records now, without waiting for a push; they arrive as `.received`, and the
	/// outcome as `.synced`.
	func refresh() async
	/// Stops syncing: nothing more is uploaded or delivered.
	func stop() async
}

public enum NodeCloudEvent: Sendable {
	/// Records fetched from iCloud, this node's own included.
	case received([NodeCloudRecord])
	/// A sync finished; `error` says why it failed, in words for the user, and is nil when it succeeded.
	case synced(error: String?)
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
