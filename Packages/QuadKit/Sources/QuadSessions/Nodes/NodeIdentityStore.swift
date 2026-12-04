import Foundation
import QuadModels

/// This installation's `NodeInfo`. The id is a UUID generated once and kept in `node.json` (`{"id":"<UUID>"}`) in
/// QuadNode's Application Support folder; a missing or unreadable file gets a fresh id, written atomically.
/// Reads and writes the file: call off the main actor.
public struct NodeIdentityStore: Sendable {
	public static let fileName = "node.json"

	public let fileURL: URL

	/// `~/Library/Application Support/QuadNode`, the same folder as `SessionMetadataStore.defaultDirectory`.
	public static var defaultDirectory: URL { URL.applicationSupportDirectory.appending(path: "QuadNode") }

	/// Tests pass a temp directory.
	public init(directory: URL = NodeIdentityStore.defaultDirectory) {
		fileURL = directory.appending(path: Self.fileName)
	}

	/// The node with this installation's id and this Mac's name; the app passes its own version.
	public func nodeInfo(appVersion: String) -> NodeInfo {
		NodeInfo(id: id(), name: Self.computerName, appVersion: appVersion)
	}

	/// The stored id, or a new one saved now. If saving fails, the new id is still returned (and replaced next launch).
	public func id() -> String {
		if let stored = try? JSONDecoder().decode(File.self, from: Data(contentsOf: fileURL)), UUID(uuidString: stored.id) != nil { return stored.id }
		let id = UUID().uuidString
		try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
		try? JSONEncoder().encode(File(id: id)).write(to: fileURL, options: .atomic)
		return id
	}

	/// The Mac's user-visible name (System Settings › General › Sharing), else its host name.
	public static var computerName: String {
		#if os(macOS)
			if let name = Host.current().localizedName, !name.isEmpty { return name }
		#endif
		return ProcessInfo.processInfo.hostName
	}

	private struct File: Codable {
		var id: String
	}
}
