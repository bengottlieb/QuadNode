import Foundation
import QuadModels
import QuadSessions

/// Which projects have uncommitted changes or unpushed commits, per git working copy. `git status` runs as a subprocess
/// on its own thread (never on the main actor: a folder-access prompt can block it), at most `pendingChangesReadLimit`
/// at once: for new working copies as projects resolve, for all of them when the app becomes active, and for one whose
/// session's turn just ended. Requests made while a read runs are coalesced into the next one.
extension Workspace {
	nonisolated static let pendingChangesReadLimit = 4
	/// The least time between two reads, so a burst of requests costs one more read.
	static let pendingChangesSpacing: Duration = .seconds(2)

	/// The session's working copy's state; another node's session gets its project's roll-up as that node published it.
	public func pendingChanges(for session: SessionSummary) -> PendingChanges? {
		if let remote = session.remote { return remote.project.pendingChanges }
		return session.cwd.flatMap { workingCopies[$0] }.flatMap { workingCopyChanges[$0] }
	}

	/// The roll-up over the distinct working copies of `sessions` (with `includesRemote`, also other nodes' projects).
	func pendingChanges(of sessions: [SessionSummary], includesRemote: Bool = true) -> PendingChanges? {
		let roots = Set(sessions.compactMap { $0.cwd.flatMap { workingCopies[$0] } })
		var all = roots.map { workingCopyChanges[$0] }
		if includesRemote {
			let remote = Dictionary(sessions.compactMap(\.remote).map { ("\($0.node.id) \($0.project.id)", $0.project.pendingChanges) }) { first, _ in first }
			all += remote.values
		}
		return PendingChanges.merged(all)
	}

	/// A local project's roll-up over its working copies, for the node snapshot.
	func pendingChanges(ofProject key: ProjectKey) -> PendingChanges? {
		let roots = Set(workingCopies.filter { projectKeys[$0.key]?.id == key.id }.values)
		return PendingChanges.merged(roots.map { workingCopyChanges[$0] })
	}

	/// Finds the working copies of newly resolved repository cwds and reads the ones not known yet.
	func resolveWorkingCopies(of cwds: some Collection<String>) async {
		guard !cwds.isEmpty else { return }
		let paths = Array(cwds)
		let found = await BlockingIO.run { paths.compactMap { cwd in GitWorkingCopy.root(containing: cwd).map { (cwd, $0) } } }
		for (cwd, root) in found { workingCopies[cwd] = root }
		refreshPendingChanges(Set(found.map(\.1)).subtracting(workingCopyChanges.keys))
	}

	/// Re-reads `roots` (nil: every known working copy) soon, coalesced with any read already queued or running.
	public func refreshPendingChanges(_ roots: Set<String>? = nil) {
		pendingChangesQueue.formUnion(roots ?? Set(workingCopies.values))
		guard pendingChangesTask == nil, !pendingChangesQueue.isEmpty else { return }
		pendingChangesTask = Task {
			while !pendingChangesQueue.isEmpty {
				let batch = pendingChangesQueue
				pendingChangesQueue = []
				for (root, changes) in await Self.readPendingChanges(batch) where workingCopyChanges[root] != changes {
					workingCopyChanges[root] = changes
				}
				try? await Task.sleep(for: Self.pendingChangesSpacing)
			}
			pendingChangesTask = nil
		}
	}

	/// Re-reads the working copies of sessions whose turn (or background work) ended since the last call; from every
	/// status refresh (`watchStatuses()`).
	func refreshPendingChangesAfterTurns() {
		var working = Set(hostedSessions.filter(\.isTurnRunning).compactMap(\.workingDirectory?.path))
		for (id, status) in processStatuses where status.phase.isWorking {
			if let cwd = sessions.first(where: { $0.id == id })?.cwd { working.insert(cwd) }
		}
		let ended = workingCwds.subtracting(working)
		workingCwds = working
		let roots = Set(ended.compactMap { workingCopies[$0] })
		if !roots.isEmpty { refreshPendingChanges(roots) }
	}
}
