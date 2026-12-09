import Foundation
import QuadModels

/// This installation's `NodeInfo`, with `node.json` (`{"id":"<UUID>"}`) in its folder. Two kinds:
/// - `thisMac()`, the app's: the id is derived from this Mac's hardware identifier and the macOS user
///   (`Hardware.nodeID`), so every QuadNode of one user on one Mac is the same node. `node.json` holds the id minted
///   before that (`previousID()`, until `forgetPreviousID()`) and otherwise the derived id, the fallback when the
///   hardware identifier can't be read.
/// - `init(directory:)`: the id is a UUID minted once into `node.json` (tests); `testInstance(directory:)` mints the same
///   way and marks the node as a test instance on this Mac (an instance started with `QUADNODE_NODE_DIRECTORY`).
/// A missing or unreadable file gets a fresh id, written atomically. Reads and writes the file: call off the main actor.
public struct NodeIdentityStore: Sendable {
	public static let fileName = "node.json"

	public let fileURL: URL
	/// Reads what the id is derived from; nil for a store that mints its id.
	let hardware: (@Sendable () -> Hardware?)?
	/// A test instance's host Mac id (`NodeInfo.testHostNodeID`); nil for any other store.
	let testHost: (@Sendable () -> String)?

	/// `~/Library/Application Support/QuadNode`, the same folder as `SessionMetadataStore.defaultDirectory`.
	public static var defaultDirectory: URL { URL.applicationSupportDirectory.appending(path: "QuadNode") }

	/// A store that mints its id and keeps it in `directory`.
	public init(directory: URL) {
		self.init(directory: directory, hardware: nil)
	}

	init(directory: URL, hardware: (@Sendable () -> Hardware?)?, testHost: (@Sendable () -> String)? = nil) {
		fileURL = directory.appending(path: Self.fileName)
		self.hardware = hardware
		self.testHost = testHost
	}

	/// The app's store: the hardware-derived id, `node.json` in `defaultDirectory`.
	public static func thisMac() -> NodeIdentityStore {
		NodeIdentityStore(directory: defaultDirectory, hardware: Hardware.current)
	}

	/// The node with this installation's id and this Mac's name; the app passes its own version.
	public func nodeInfo(appVersion: String) -> NodeInfo {
		#if os(macOS)
			NodeInfo(id: id(), name: Self.computerName, appVersion: appVersion, testHostNodeID: testHost?())
		#else
			NodeInfo(id: id(), name: Self.computerName, appVersion: appVersion, isRemoteClient: true)
		#endif
	}

	/// The derived id (saved as the fallback when nothing is stored), else the stored id, else a new one saved now. If
	/// saving fails, the new id is still returned (and replaced next launch).
	public func id() -> String {
		let stored = storedID()
		if let derived = hardware?()?.nodeID {
			if stored == nil { save(derived) }
			return derived
		}
		if let stored { return stored }
		let id = UUID().uuidString
		save(id)
		return id
	}

	/// The id this store's node had before its hardware-derived one, whose iCloud record is to be deleted; nil when
	/// there's none, for a minting store, and while the hardware identifier can't be read.
	public func previousID() -> String? {
		guard let derived = hardware?()?.nodeID, let stored = storedID(), stored != derived else { return nil }
		return stored
	}

	/// The previous id is retired: `node.json` holds the derived id from now on. Does nothing for a minting store.
	public func forgetPreviousID() {
		if let derived = hardware?()?.nodeID { save(derived) }
	}

	/// The Mac's user-visible name (System Settings › General › Sharing), else its host name.
	public static var computerName: String {
		#if os(macOS)
			if let name = Host.current().localizedName, !name.isEmpty { return name }
		#endif
		return ProcessInfo.processInfo.hostName
	}

	private func storedID() -> String? {
		guard let stored = try? JSONDecoder().decode(File.self, from: Data(contentsOf: fileURL)), UUID(uuidString: stored.id) != nil else { return nil }
		return stored.id
	}

	private func save(_ id: String) {
		try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
		try? JSONEncoder().encode(File(id: id)).write(to: fileURL, options: .atomic)
	}

	private struct File: Codable {
		var id: String
	}
}
