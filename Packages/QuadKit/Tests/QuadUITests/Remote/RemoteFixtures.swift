import Foundation
import QuadModels
import QuadSessions
@testable import QuadUI

/// Other nodes' snapshots and a workspace listing them, for the remote session tests.
@MainActor enum RemoteFixtures {
	static let app = NodeProject(identity: .remote("github.com/owner/app"), displayName: "App", path: "/Users/them/App")

	static func session(_ id: String, phase: SessionPhase = .inactive, project: String = app.id, branch: String? = nil, minutes: Double = 1) -> NodeSession {
		var session = NodeSession(id: id, rawID: id, provider: "claude", modified: .now.addingTimeInterval(-minutes * 60), project: project, phase: phase.rawValue)
		session.title = "Remote \(id)"
		session.gitBranch = branch
		session.cwd = "/Users/them/App"
		if phase == .waitingForYou { session.waitingReason = "permission prompt" }
		if phase != .inactive { session.ownerApp = "terminal" }
		return session
	}

	static func node(_ id: String = "studio", sessions: [NodeSession], projects: [NodeProject] = [app], connected: Bool = true, receivedAt: Date = .now) -> RemoteNode {
		let snapshot = NodeSnapshot(node: NodeInfo(id: id, name: id.capitalized, appVersion: "1.0"), generatedAt: receivedAt, projects: projects, sessions: sessions)
		return RemoteNode(snapshot: snapshot, receivedAt: receivedAt, source: .nearby, isConnected: connected)
	}

	static func local(_ id: String, cwd: String? = "/tmp/\(UUID().uuidString)", branch: String? = nil, minutes: Double = 2) -> SessionSummary {
		SessionSummary(id: id, fileURL: URL(filePath: "/dev/null"), cwd: cwd, modified: .now.addingTimeInterval(-minutes * 60), gitBranch: branch)
	}

	/// A workspace listing `local` sessions and the sessions of `nodes`.
	static func workspace(store: any SessionStore = DemoSessionStore(), projects: any ProjectResolving = RepoResolver(), local: [SessionSummary], nodes: [RemoteNode]) -> Workspace {
		let workspace = Workspace(store: store, projects: projects)
		workspace.checksGuard = false
		workspace.allSessions = local
		workspace.updateVisibleSessions()
		workspace.replaceRemoteSessions(from: nodes)
		return workspace
	}

	/// Polls (yielding the main actor) until `condition` holds or about two seconds pass.
	static func eventually(_ condition: () -> Bool) async -> Bool {
		for _ in 0..<200 where !condition() { try? await Task.sleep(for: .milliseconds(10)) }
		return condition()
	}
}

extension Workspace {
	func session(_ id: String) -> SessionSummary? {
		sessions.first { $0.id == id }
	}
}
