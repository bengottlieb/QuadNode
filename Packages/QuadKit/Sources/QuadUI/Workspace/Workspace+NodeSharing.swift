import Foundation
import QuadLink
import QuadModels
import QuadSessions

/// Publishing this node's sessions to the user's other Macs through `nodeLink`, while sharing is on.
extension Workspace {
	/// This node's snapshot of the listed sessions with their current status; nil while neither the local network nor
	/// iCloud side of the link is on, so nothing is built while sharing is off.
	func localNodeSnapshot(now: Date = .now) -> NodeSnapshot? {
		guard let nodeLink, nodeLink.isPublishing, let node = nodeLink.node else { return nil }
		return NodeSnapshot(node: node, sessions: sessions, status: { self.status(for: $0, now: now) }, project: { summary in
			let key = project(for: summary)
			return (key, projectIdentity(for: key))
		}, now: now, power: nodeLink.power)
	}

	/// Hands the link the current snapshot; it skips an unchanged one and rate-limits sends. Runs on every status refresh
	/// (`watchStatuses()`), which also follows list and hidden-flag changes.
	func publishNodeSnapshot() {
		guard let snapshot = localNodeSnapshot() else { return }
		nodeLink?.publish(snapshot)
	}

	/// The project's identity, from cache; a repository not resolved yet counts as a folder until its remote is read
	/// off the main actor, which publishes again.
	func projectIdentity(for key: ProjectKey) -> ProjectIdentity {
		guard key.kind == .repo else { return identityResolver.identity(for: key) }
		if let identity = projectIdentities[key.rootPath] { return identity }
		resolveIdentity(of: key)
		return .folder(key.displayName)
	}

	private func resolveIdentity(of key: ProjectKey) {
		guard resolvingIdentityRoots.insert(key.rootPath).inserted else { return }
		let resolver = identityResolver
		Task {
			let identity = await BlockingIO.run { resolver.identity(for: key) }
			projectIdentities[key.rootPath] = identity
			resolvingIdentityRoots.remove(key.rootPath)
			publishNodeSnapshot()
			updateLocalProjectIdentities()
		}
	}
}
