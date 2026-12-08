import Foundation
import QuadSessions

/// Which project each session groups under. Resolving reads `.git` entries on disk, which can block indefinitely
/// (a folder-access prompt, a dataless cloud file), so it never runs on the main actor: views only read `projectKeys`.
extension Workspace {
	/// The session's resolved project; until its cwd is resolved (or if resolving never returns), a folder group by cwd.
	/// A remote session joins the local project with the same identity, else gets its own (`RemoteSession.projectKey`).
	public func project(for session: SessionSummary) -> ProjectKey {
		if let remote = session.remote { return localProjectsByIdentity[remote.session.project] ?? remote.projectKey }
		guard let cwd = session.cwd else { return .unknown }
		return projectKeys[cwd] ?? .folder(cwd)
	}

	/// Starts resolving the cwds of `sessions` that aren't resolved or in progress yet. Each runs on its own thread and is
	/// stored as soon as it's known, so one blocked path doesn't hold up the others.
	@discardableResult func resolveProjects() -> Task<Void, Never> {
		let pending = Set(sessions.compactMap(\.cwd)).subtracting(projectKeys.keys).subtracting(resolvingProjectPaths)
		resolvingProjectPaths.formUnion(pending)
		let resolver = projects
		let task = Task {
			await withTaskGroup(of: (String, ProjectKey).self) { group in
				for cwd in pending {
					group.addTask { (cwd, await BlockingIO.run { resolver.project(forPath: cwd) }) }
				}
				for await (cwd, key) in group {
					projectKeys[cwd] = key
					resolvingProjectPaths.remove(cwd)
				}
			}
			await resolveWorkingCopies(of: pending.filter { projectKeys[$0]?.kind == .repo })
			updateLocalProjectIdentities()
		}
		projectResolution = task
		return task
	}
}
