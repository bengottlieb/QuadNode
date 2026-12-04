import Foundation

/// Where `NodeLink` gets its key. The app uses `ICloudNodeLinkKey`; tests pass a fixed key and touch neither CloudKit
/// nor the Keychain.
public protocol NodeLinkKeySource: Sendable {
	/// The key saved on this Mac, read without the network; nil when there is none.
	func cachedKey() async -> Data?
	/// The account's key, fetched now (and saved for the next offline start). Throws `NodeLinkUnavailable` when it can't.
	func currentKey() async throws -> Data
}

/// Why the link can't run, in words for the user.
public struct NodeLinkUnavailable: LocalizedError, Sendable, Hashable {
	public let reason: String

	public init(_ reason: String) {
		self.reason = reason
	}

	public var errorDescription: String? { reason }
}

/// The same key every time, cached and current (tests).
public struct FixedNodeLinkKey: NodeLinkKeySource {
	public let key: Data

	public init(_ key: Data) {
		self.key = key
	}

	public func cachedKey() async -> Data? { key }
	public func currentKey() async throws -> Data { key }
}
