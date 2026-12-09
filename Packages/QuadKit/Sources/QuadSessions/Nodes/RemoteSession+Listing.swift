import Foundation
import QuadModels

public extension RemoteSession {
	/// A node that isn't connected and hasn't sent a snapshot for this long (a day) is left out of the listing.
	static let nodeRetention: TimeInterval = RemoteNode.retention

	/// The sessions of `nodes` as listed summaries, skipping nodes not connected and not heard from within `nodeRetention`.
	static func summaries(from nodes: some Sequence<RemoteNode>, now: Date = .now) -> [SessionSummary] {
		nodes.filter { $0.isListed(now: now) }.flatMap { remote in
			let projects = Dictionary(remote.snapshot.projects.map { ($0.id, $0) }) { first, _ in first }
			return remote.snapshot.sessions.map { session in
				let project = projects[session.project] ?? NodeProject(identity: ProjectIdentity(id: session.project), displayName: "", path: "")
				return SessionSummary(remote: RemoteSession(node: remote.snapshot.node, isConnected: remote.isConnected, receivedAt: remote.receivedAt, session: session, project: project, power: remote.snapshot.power, load: remote.snapshot.load))
			}
		}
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
