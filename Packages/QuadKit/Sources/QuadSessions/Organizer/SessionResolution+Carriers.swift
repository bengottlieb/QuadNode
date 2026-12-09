import Foundation
import QuadModels

/// Which session carries a working copy's pending changes: the newest candidate sharing it.
extension SessionResolution {
	/// The key sessions share a working copy by: another node's session by node and project (its changes are that
	/// project's roll-up there), a local one by its working copy root (`root`, nil when unknown). The two never collide.
	public static func workingCopyKey(_ session: SessionSummary, root: String?) -> String? {
		if let remote = session.remote { return "node \(remote.node.id) \(remote.project.id)" }
		return root.map { "local \($0)" }
	}

	/// The ids of the newest session (latest `modified`, ties by id) per working copy key among `candidates`; sessions
	/// without a key carry nothing. Pass only candidates (`isCandidate`), so an archived, hidden or given-up session never
	/// takes the role from the next newest.
	public static func carriers(of candidates: some Sequence<SessionSummary>, workingCopy: (SessionSummary) -> String?) -> Set<String> {
		var newest: [String: SessionSummary] = [:]
		for session in candidates {
			guard let key = workingCopy(session) else { continue }
			if let current = newest[key], (current.modified, current.id) >= (session.modified, session.id) { continue }
			newest[key] = session
		}
		return Set(newest.values.map(\.id))
	}
}
