import Foundation
import QuadModels

public extension NodeSnapshot {
	/// How many sessions a snapshot carries by default: the newest 200, which keeps it small enough for every transport.
	static let defaultSessionLimit = 200

	/// This node's snapshot from its listed sessions. Publishes the newest `limit` sessions that `isPublished` lets
	/// through (newest first, then by id), and the distinct projects of those sessions (sorted by identity id), so equal
	/// inputs give an equal snapshot. `project` is only asked about published sessions and may block on the filesystem.
	/// `power` and `load` are this node's power state and load, as `NodeLink.power` and `NodeLink.load` have them. `pendingChanges` is a project's roll-up over its
	/// working copies; projects sharing an identity (two checkouts) are merged.
	init(node: NodeInfo, sessions: [SessionSummary], status: (SessionSummary) -> SessionProcessStatus, project: (SessionSummary) -> (ProjectKey, ProjectIdentity), pendingChanges: (ProjectKey) -> PendingChanges? = { _ in nil }, now: Date, limit: Int = NodeSnapshot.defaultSessionLimit, power: NodePower? = nil, load: NodeLoad? = nil) {
		let published = sessions.filter(Self.isPublished).sorted { lhs, rhs in
			lhs.modified != rhs.modified ? lhs.modified > rhs.modified : lhs.id < rhs.id
		}.prefix(max(0, limit))
		var projects: [String: NodeProject] = [:]
		var keys: [String: Set<ProjectKey>] = [:]
		let nodeSessions = published.map { summary in
			let (key, identity) = project(summary)
			keys[identity.id, default: []].insert(key)
			let candidate = NodeProject(identity: identity, displayName: key.displayName, path: key.rootPath)
			// Two checkouts of one repository on this Mac share an identity: keep the first path alphabetically.
			if projects[identity.id].map({ $0.path > candidate.path }) ?? true { projects[identity.id] = candidate }
			return NodeSession(summary: summary, status: status(summary), project: identity.id)
		}
		for (id, members) in keys {
			projects[id]?.pendingChanges = PendingChanges.merged(members.map(pendingChanges))
		}
		self.init(node: node, generatedAt: now, projects: projects.values.sorted { $0.id < $1.id }, sessions: nodeSessions, power: power, load: load)
	}

	/// Whether a listed session goes into this node's snapshot: every session this node lists, except those hidden in
	/// QuadNode and other nodes' sessions (republished, two nodes would echo each other's sessions back and forth).
	static func isPublished(_ summary: SessionSummary) -> Bool {
		!summary.isHidden && !summary.isRemote
	}
}
