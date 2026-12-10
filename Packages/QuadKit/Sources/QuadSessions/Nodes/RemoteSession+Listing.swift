import Foundation
import QuadModels

public extension RemoteSession {
	/// A node that isn't connected and hasn't sent a snapshot for this long (a day) is left out of the listing.
	static let nodeRetention: TimeInterval = RemoteNode.retention

	/// The sessions of `nodes` as listed summaries, skipping nodes not connected and not heard from within `nodeRetention`.
	/// A session two or more of them list (one Mac's leftover test instance, a stale copy) is listed once, from the node
	/// `listingNodes(of:)` picks. Its status is current while the node is connected or was heard from within
	/// `cloudFreshness` (`RemoteSession.isStatusCurrent`; nil: only while connected).
	static func summaries(from nodes: some Sequence<RemoteNode>, now: Date = .now, cloudFreshness: TimeInterval? = nil) -> [SessionSummary] {
		let listed = nodes.filter { $0.isListed(now: now) }
		let listingNodes = listingNodes(of: listed)
		return listed.flatMap { remote in
			let projects = Dictionary(remote.snapshot.projects.map { ($0.id, $0) }) { first, _ in first }
			let isStatusCurrent = remote.isStatusCurrent(cloudFreshness: cloudFreshness, now: now)
			return remote.snapshot.sessions.filter { listingNodes[$0.id] == remote.id }.map { session in
				let project = projects[session.project] ?? NodeProject(identity: ProjectIdentity(id: session.project), displayName: "", path: "")
				return SessionSummary(remote: RemoteSession(node: remote.snapshot.node, isConnected: remote.isConnected, receivedAt: remote.receivedAt, session: session, project: project, power: remote.snapshot.power, load: remote.snapshot.load, isStatusCurrent: isStatusCurrent))
			}
		}
	}

	/// Per session id (`NodeSession.id`), the id of the node whose copy is listed: a connected node first, then the one
	/// heard from last (`receivedAt`, then `generatedAt`), then the lower node id.
	static func listingNodes(of nodes: [RemoteNode]) -> [String: String] {
		var best: [String: RemoteNode] = [:]
		for remote in nodes {
			for session in remote.snapshot.sessions where best[session.id].map({ isPreferred(remote, over: $0) }) ?? true {
				best[session.id] = remote
			}
		}
		return best.mapValues(\.id)
	}

	private static func isPreferred(_ lhs: RemoteNode, over rhs: RemoteNode) -> Bool {
		guard lhs.isConnected == rhs.isConnected else { return lhs.isConnected }
		return (lhs.receivedAt, lhs.snapshot.generatedAt, rhs.id) > (rhs.receivedAt, rhs.snapshot.generatedAt, lhs.id)
	}

	/// The sidebar group of its project when no local project has the same identity: the scratch group, or a group of its
	/// own whose id is `remote-project:<identity id>` (stable across launches, never a local path), named as the node
	/// names it.
	var projectKey: ProjectKey {
		let identity = project.identity
		switch identity {
		case .scratch: return .scratch
		case .remote: return ProjectKey(rootPath: ProjectKey.remotePrefix + identity.id, displayName: projectName, kind: .repo)
		case .folder, .other: return ProjectKey(rootPath: ProjectKey.remotePrefix + identity.id, displayName: projectName, kind: .folder)
		}
	}

	/// The node's name for the project, else the last part of its identity.
	var projectName: String {
		guard project.displayName.isEmpty else { return project.displayName }
		switch project.identity {
		case .remote(let value): return URL(filePath: value).lastPathComponent
		case .folder(let name): return name
		case .scratch: return ProjectKey.scratch.displayName
		case .other(let id): return id
		}
	}
}

public extension ProjectKey {
	/// The project section's tooltip: its path, or for a project only other nodes have, its git remote (else its name),
	/// never the `remote-project:` id.
	var help: String {
		guard rootPath.hasPrefix(Self.remotePrefix) else { return rootPath }
		if case .remote(let remote) = ProjectIdentity(id: String(rootPath.dropFirst(Self.remotePrefix.count))) { return remote }
		return displayName
	}

	/// How `RemoteSession.projectKey` marks a project only other nodes have.
	static let remotePrefix = "remote-project:"
}
