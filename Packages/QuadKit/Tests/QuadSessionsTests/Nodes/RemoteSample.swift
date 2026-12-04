import Foundation
import QuadModels
@testable import QuadSessions

/// Other nodes' snapshots for the remote session tests, at `Sample.now`.
enum RemoteSample {
	static let app = NodeProject(identity: .remote("github.com/owner/app"), displayName: "App", path: "/Users/them/App")

	static func session(_ id: String, phase: SessionPhase = .inactive, provider: String = "claude", project: String = app.id, minutes: Double = 0) -> NodeSession {
		var session = NodeSession(id: id, rawID: id, provider: provider, modified: Sample.now - minutes * 60, project: project, phase: phase.rawValue)
		session.title = "Remote \(id)"
		session.cwd = "/Users/them/App"
		return session
	}

	static func node(_ id: String = "studio", name: String = "Studio", sessions: [NodeSession], projects: [NodeProject] = [app], connected: Bool = true, receivedAt: Date = Sample.now) -> RemoteNode {
		let snapshot = NodeSnapshot(node: NodeInfo(id: id, name: name, appVersion: "1.0"), generatedAt: receivedAt, projects: projects, sessions: sessions)
		return RemoteNode(snapshot: snapshot, receivedAt: receivedAt, source: .nearby, isConnected: connected)
	}

	static func summary(_ session: NodeSession, connected: Bool = true) -> SessionSummary {
		RemoteSession.summaries(from: [node(sessions: [session], connected: connected)], now: Sample.now)[0]
	}
}
