import Foundation
import QuadLink
import QuadModels
import QuadSessions

/// Publishing this node's sessions to the user's other Macs through `nodeLink`, while sharing is on, and handing it the
/// transcripts of those sessions for the Macs that follow them, and the hosted sessions they may control.
extension Workspace {
	/// This node's snapshot of the listed sessions with their current status; nil while neither the local network nor
	/// iCloud side of the link is on, so nothing is built while sharing is off.
	func localNodeSnapshot(now: Date = .now) -> NodeSnapshot? {
		guard let nodeLink, nodeLink.isPublishing, let node = nodeLink.node else { return nil }
		return NodeSnapshot(node: node, sessions: publishableSessions, status: { self.status(for: $0, now: now) }, project: { summary in
			let key = project(for: summary)
			return (key, projectIdentity(for: key))
		}, pendingChanges: pendingChanges(ofProject:), now: now, power: nodeLink.power, load: nodeLink.load)
	}

	/// Hands the link the current snapshot; it skips an unchanged one and rate-limits sends. Runs on every status refresh
	/// (`watchStatuses()`), which also follows list and hidden-flag changes and git state (`workingCopyChanges`).
	func publishNodeSnapshot() {
		guard let snapshot = localNodeSnapshot() else { return }
		nodeLink?.publish(snapshot)
	}

	/// The transcript file of a session this node publishes, for another node following it: a listed session that
	/// `NodeSnapshot.isPublished` lets through (not hidden, not another node's) and that wasn't given up to another Mac,
	/// either a `claude` session or, when the follower reads that format (`formats`), a Codex session's feed file
	/// (`Workspace+CodexFeeds`). Nil for anything else.
	func followableTranscript(_ id: String, formats: [String] = []) -> URL? {
		guard let session = sessions.first(where: { $0.id == id }), NodeSnapshot.isPublished(session), givenUp(session) == nil else { return nil }
		switch session.provider {
		case .claude: return session.fileURL
		case .codex: return formats.contains(TranscriptFollow.codexFormat) ? codexFeed(for: session) : nil
		case .remote: return nil
		}
	}

	/// The hosted session running a session this node publishes, for other nodes controlling it (docs/protocol.md §7).
	/// Nil for any other session, which other nodes can only follow.
	func controllableSession(_ id: String) -> HostedSession? {
		hostedSessions.first { $0.sessionId == id }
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
