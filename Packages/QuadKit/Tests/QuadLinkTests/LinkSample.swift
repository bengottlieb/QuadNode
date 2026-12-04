import Foundation
import Nearby
import QuadModels
@testable import QuadLink

/// A key source whose cached and current keys a test chooses; `nil` current means the account can't be reached.
struct ScriptedKeys: NodeLinkKeySource {
	var cached: Data?
	var current: Data?

	func cachedKey() async -> Data? { cached }

	func currentKey() async throws -> Data {
		guard let current else { throw NodeLinkUnavailable("Sign in to iCloud.") }
		return current
	}
}

enum LinkSample {
	static let key = Data(repeating: 7, count: 32)
	static let local = NodeInfo(id: "local", name: "Here", appVersion: "1.0")
	static let start = Date(timeIntervalSince1970: 1_800_000_000)

	static func peer(_ id: String, state: NearbyPeer.State = .connected) -> NearbyPeer {
		NearbyPeer(id: .init(rawValue: id), displayName: id, state: state)
	}

	static func snapshot(node: String = "local", sessions: [String] = ["s1"], phase: String = "idle", at seconds: TimeInterval = 0) -> NodeSnapshot {
		let nodeSessions = sessions.map { NodeSession(id: $0, rawID: $0, provider: "claude", modified: start, project: "scratch", phase: phase) }
		return NodeSnapshot(node: NodeInfo(id: node, name: node, appVersion: "1.0"), generatedAt: start.addingTimeInterval(seconds), projects: [NodeProject(identity: .scratch, displayName: "Scratch", path: "")], sessions: nodeSessions)
	}

	static func message(_ snapshot: NodeSnapshot) throws -> NodeSnapshotMessage {
		NodeSnapshotMessage(snapshot: try snapshot.encoded())
	}

	/// Polls (yielding the main actor) until `condition` holds or about two seconds pass.
	@MainActor static func eventually(_ condition: () -> Bool) async -> Bool {
		for _ in 0..<200 where !condition() { try? await Task.sleep(for: .milliseconds(10)) }
		return condition()
	}
}
