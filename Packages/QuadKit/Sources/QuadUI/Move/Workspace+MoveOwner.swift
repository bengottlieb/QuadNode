import Foundation
import QuadLink
import QuadModels
import QuadSessions

#if os(macOS)
	/// This node as the owner of a session another Mac asks to move to itself (docs/protocol.md §9): whether it can
	/// move now and the offer. `WorkspaceMoveOwner` hands these to the link.
	extension Workspace {
		/// Available when the session guard is on with the app's own helper (so every process here refuses the session's
		/// prompts once it's marked), and either a hosted session has it with nothing running, pending or sending, or
		/// Continue in QuadNode would take it (another app has it, guarded, idle and quiet), or nothing runs it. Nil for a
		/// session this node doesn't publish or gave up. A pending moved mark (this move's own) blocks nothing. Reads only
		/// observed state, so the live-state watch follows it.
		func moveAvailability(of id: String) -> SessionTakeOver? {
			guard let session = sessions.first(where: { $0.id == id }), session.provider == .claude, NodeSnapshot.isPublished(session), givenUp(session) == nil else { return nil }
			if !isGuardInstalled { return .blocked(reason: MoveSessionText.guardOff) }
			if !isGuardHelperCurrent { return .blocked(reason: MoveSessionText.guardOutdated) }
			if let hosted = hostedSession(for: session) { return Self.moveAvailability(of: hosted) }
			switch takeOverBlocker(for: session) {
			case nil, .notOwnedElsewhere?: return .available
			case .historyOnly?, .onAnotherMac?: return nil
			case let blocker?: return .blocked(reason: blocker.message)
			}
		}

		static func moveAvailability(of hosted: HostedSession) -> SessionTakeOver {
			guard hosted.isProcessRunning else { return .available }
			if hosted.isTurnRunning { return .blocked(reason: MoveSessionText.hostedWorking) }
			if !hosted.fold.pendingApprovals.isEmpty { return .blocked(reason: MoveSessionText.hostedWaiting) }
			if hosted.sendTask != nil { return .blocked(reason: MoveSessionText.hostedSending) }
			return .available
		}

		/// The offer for a `prepare`: availability, the transcript's size, the working copy's branch and uncommitted
		/// changes (one `git status`), where it runs, and the SHA-256 of the receiver's prefix when it named a size.
		func moveOffer(for id: String, existingSize: UInt64?) async -> SessionMoveOffer? {
			guard let session = sessions.first(where: { $0.id == id }), let file = session.fileURL, let availability = moveAvailability(of: id) else { return nil }
			let cwd = session.cwd
			let project = project(for: session)
			let facts = await BlockingIO.run { MoveOfferFacts(file: file, cwd: cwd, existingSize: existingSize) }
			guard let size = facts.size else { return nil }
			let root = project.kind == .scratch ? nil : project.rootPath
			return SessionMoveOffer(availability: availability, size: size, gitBranch: facts.branch ?? session.gitBranch, uncommittedChanges: facts.uncommitted, workingDirectory: cwd, projectRoot: root, prefixSHA256: facts.prefixSHA256)
		}
	}

	/// What the offer reads from disk and git, off the main actor.
	struct MoveOfferFacts: Sendable {
		var size: UInt64?
		var prefixSHA256: String?
		var branch: String?
		var uncommitted = UncommittedChanges.unknown

		init(file: URL, cwd: String?, existingSize: UInt64?) {
			size = (try? FileManager.default.attributesOfItem(atPath: file.path)[.size] as? NSNumber)?.uint64Value
			if let existingSize { prefixSHA256 = try? TranscriptHash.sha256(of: file, first: existingSize) }
			guard let cwd, let root = GitWorkingCopy.root(containing: cwd), let status = GitWorkingCopy.status(at: root) else { return }
			branch = status.branch
			uncommitted = status.hasUncommitted ? .dirty(count: status.changeCount) : .clean
		}
	}
#endif
