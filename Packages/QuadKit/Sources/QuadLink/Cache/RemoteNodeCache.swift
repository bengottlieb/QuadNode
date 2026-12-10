import Foundation
import QuadModels

/// The other nodes as this node last knew them, in `<node folder>/RemoteNodes.json`, so the next launch lists their
/// sessions at once instead of after Nearby connects or iCloud is fetched. Display only: what's loaded is marked not
/// connected, and routing (`route(to:)`) never reads `remoteNodes`. Blocking file I/O: call off the main actor.
public struct RemoteNodeCache: Sendable {
	public static let fileName = "RemoteNodes.json"

	public let fileURL: URL

	public init(directory: URL) {
		fileURL = directory.appending(path: Self.fileName)
	}

	/// The saved nodes still listed (`RemoteNode.isListed`) with an accepted snapshot version, none connected; empty when
	/// there's no file or it can't be read.
	public func load(now: Date = .now) -> [RemoteNode] {
		guard let data = try? Data(contentsOf: fileURL), let entries = try? Self.decoder.decode([Entry].self, from: data) else { return [] }
		return entries.compactMap { entry in
			guard let snapshot = try? NodeSnapshot.decode(entry.snapshot), snapshot.isAccepted else { return nil }
			let node = RemoteNode(snapshot: snapshot, receivedAt: entry.receivedAt, source: RemoteNode.Source(rawValue: entry.source) ?? .cloud, isConnected: false, lastHeardAt: entry.lastHeardAt)
			return node.isListed(now: now) ? node : nil
		}
	}

	/// Replaces the file with `nodes`, atomically.
	public func save(_ nodes: [RemoteNode]) throws {
		let entries = try nodes.map { Entry(snapshot: try $0.snapshot.encoded(), receivedAt: $0.receivedAt, source: $0.source.rawValue, lastHeardAt: $0.lastHeardAt) }
		try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
		try Self.encoder.encode(entries).write(to: fileURL, options: .atomic)
	}

	/// One node: its snapshot in the snapshot's own encoding (read back with its tolerant decoder), when it arrived and how,
	/// and when it was last heard from (missing in older files: `receivedAt`).
	private struct Entry: Codable {
		var snapshot: Data
		var receivedAt: Date
		var source: String
		var lastHeardAt: Date?
	}

	private static var encoder: JSONEncoder { NodeSnapshot.encoder() }
	private static var decoder: JSONDecoder { NodeSnapshot.decoder() }
}
