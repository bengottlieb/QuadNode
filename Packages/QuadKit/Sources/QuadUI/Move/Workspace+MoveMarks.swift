import Foundation
import QuadLink
import QuadModels
import QuadSessions

#if os(macOS)
	import QuadGuardCore

	/// The session guard's moved marks as this node's owner side writes them (docs/protocol.md §9), mirrored in
	/// `movedAway`. At launch no move is under way (the link keeps moves in memory), so a **pending** mark is stale and
	/// cleared. A **committed** mark left by a crash is kept and treated as moved: the receiver may have installed the
	/// session already, and clearing it could let both Macs continue it; it becomes **moved** once that Mac lists the
	/// session, and Reclaim brings it back.
	extension Workspace {
		/// Turns moving sessions on (before the link starts): the link gets this workspace as owner and receiver,
		/// stale pending marks are cleared and the rest read. `guardDirectory` and `projectsDirectory` default to the
		/// guard's and the CLI's; tests pass temporary folders.
		public func enableMoves(nodeDirectory: URL, projectsDirectory: URL? = nil, guardDirectory: URL = GuardStore.standardDirectory) {
			let projects = projectsDirectory ?? FileManager.default.homeDirectoryForCurrentUser.appending(path: ".claude/projects", directoryHint: .isDirectory)
			moveFiles = MoveFiles(nodeDirectory: nodeDirectory, projectsDirectory: projects, guardDirectory: guardDirectory)
			nodeLink?.moveOwner = WorkspaceMoveOwner(workspace: self)
			nodeLink?.moveReceiver = WorkspaceMoveReceiver(workspace: self)
			loadMovedMarks(clearingPending: true)
		}

		/// Reads every moved mark into `movedAway`; at launch, clears the pending ones first.
		func loadMovedMarks(clearingPending: Bool) {
			guard let store = guardStore else { return }
			var marks = store.movedMarks()
			if clearingPending {
				for (id, mark) in marks where mark.state == .pending {
					try? store.clearMovedMark(sessionId: id)
					marks[id] = nil
				}
			}
			for id in Set(movedAway.keys).union(marks.keys) {
				setMovedAway(marks[id].map(MovedAway.init), for: id)
			}
		}

		var guardStore: GuardStore? {
			moveFiles.map { GuardStore(directory: $0.guardDirectory) }
		}

		func writeMovedMark(_ mark: SessionMoveMark, for id: String) async throws {
			guard let store = guardStore else { throw CocoaError(.fileWriteUnknown) }
			let written = MovedMark(moveID: mark.moveID, targetNodeID: mark.targetNodeID, targetNodeName: mark.targetNodeName, state: MovedMark.State(mark.state), snapshotSize: mark.snapshotSize)
			try await BlockingIO.run { Result { try store.writeMovedMark(written, sessionId: id) } }.get()
			setMovedAway(MovedAway(written), for: id)
		}

		/// Removes the session's moved mark only when it's `moveID`'s.
		func clearMovedMark(for id: String, moveID: UUID) async {
			guard let store = guardStore else { return }
			let cleared = await BlockingIO.run {
				guard store.movedMark(sessionId: id)?.moveID == moveID else { return false }
				return (try? store.clearMovedMark(sessionId: id)) != nil
			}
			if cleared || movedAway[id]?.moveID == moveID { setMovedAway(nil, for: id) }
		}

		/// Removes whatever moved mark the session has: it was installed here, so this node continues it again.
		func clearAnyMovedMark(for id: String) async {
			guard let store = guardStore else { return }
			await BlockingIO.run { try? store.clearMovedMark(sessionId: id) }
			setMovedAway(nil, for: id)
		}

		/// A committed mark (left by a crash) becomes moved once the Mac it names lists the session.
		func settleCommittedMarks() {
			guard let store = guardStore else { return }
			for (id, away) in movedAway where away.state == .committed && sessions.contains(where: { $0.remote?.node.id == away.nodeID && $0.rawID == id }) {
				Task {
					let moved = await BlockingIO.run { () -> MovedMark? in
						guard var mark = store.movedMark(sessionId: id), mark.moveID == away.moveID, mark.state == .committed else { return nil }
						mark.state = .moved
						mark.at = .now
						return (try? store.writeMovedMark(mark, sessionId: id)) != nil ? mark : nil
					}
					guard let moved else { return }
					setMovedAway(MovedAway(moved), for: id)
					publishNodeSnapshot()
				}
			}
		}
	}

	extension MovedMark.State {
		init(_ state: SessionMoveMark.State) {
			switch state {
			case .pending: self = .pending
			case .committed: self = .committed
			case .moved: self = .moved
			}
		}
	}

	extension MovedAway {
		init(_ mark: MovedMark) {
			let state: SessionMoveMark.State = switch mark.state {
			case .pending: .pending
			case .committed: .committed
			case .moved: .moved
			}
			self.init(moveID: mark.moveID, nodeID: mark.targetNodeID, nodeName: mark.targetNodeName, state: state)
		}
	}
#endif
