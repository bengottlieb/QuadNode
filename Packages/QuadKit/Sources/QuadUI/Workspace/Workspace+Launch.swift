import Foundation
import QuadModels
import QuadSessions
#if os(macOS)
	import QuadDriver

	extension Workspace {
		/// Starts a new session in `folder` and selects it.
		public func startSession(in folder: URL) {
			let hosted = HostedSession(workingDirectory: folder)
			launch(hosted, CLIConfiguration.fromSettings(workingDirectory: folder))
		}

		public func resume(_ session: SessionSummary, fork: Bool) async {
			guard canContinue(session) else { return }
			await open(session, fork: fork)
		}

		/// Reserve the source before the first suspension, including for a guarded takeover.
		func open(_ session: SessionSummary, fork: Bool, takingOver: Bool = false) async {
			guard session.provider == .claude, hostedSession(for: session) == nil, openingSessionIDs.insert(session.id).inserted else { return }
			defer { openingSessionIDs.remove(session.id) }
			await continueSession(session.id, fork: fork, takingOver: takingOver)
		}

		func continueSession(_ id: String, fork: Bool, takingOver: Bool = false, replacing previous: HostedSession? = nil) async {
			do {
				let session = try await checkedSession(id, takingOver: takingOver, recovering: previous != nil, waitForCheckpoint: previous != nil)
				let repaired = try await Self.repairStaleBranch(of: session)
				let entries = try await store.entries(for: session)
				let history = await TranscriptFold.build(sessionId: id, entries: entries, includesQueuedPrompts: false)
				let current = try await checkedSession(id, takingOver: takingOver, recovering: previous != nil, waitForCheckpoint: repaired)
				try Task.checkCancellation()
				guard previous.map({ hostedSession(id: $0.id) != nil && !closingHostedIDs.contains($0.id) }) ?? true else { return }
				guard hostedSession(for: current)?.id == previous?.id else { return }
				let folder = current.cwd.map { URL(filePath: $0) } ?? previous?.workingDirectory ?? FileManager.default.homeDirectoryForCurrentUser
				let title = fork ? "Fork of \(current.displayTitle)" : current.displayTitle
				let configuration = CLIConfiguration.fromSettings(workingDirectory: folder, resumeSessionId: id, forkSession: fork, name: fork ? title : nil)
				if let previous, !fork {
					await previous.restart(sessionId: id, history: history, backend: CLIDriver(configuration: configuration))
				} else {
					let hosted = HostedSession(workingDirectory: folder, title: title, resumedSessionId: fork ? nil : id, history: history)
					if let previous {
						hosted.draft = previous.draft
						hostedSessions.removeAll { $0.id == previous.id }
					}
					launch(hosted, configuration)
				}
			} catch is CancellationError {
				return
			} catch {
				takeOverRefusal = error.localizedDescription
			}
		}

		/// Read the current owner from the store both before repair and after loading the transcript.
		private func checkedSession(_ id: String, takingOver: Bool, recovering: Bool, waitForCheckpoint: Bool) async throws -> SessionSummary {
			guard let session = try await store.sessions().first(where: { $0.provider == .claude && $0.id == id }) else {
				throw ContinuationRefusal(reason: "The session is no longer listed.")
			}
			if !takingOver && !session.isReadOnly { return session }
			guard takingOver || recovering else {
				throw ContinuationRefusal(reason: "Another process opened this session.")
			}
			await refreshGuardState()
			var statuses = await store.processStatuses(for: [session])
			if checksGuard { statuses = await Self.markingGuardedOwners(statuses) }
			let status = statuses[id] ?? SessionStatusRules.inactive(session)
			if let blocker = TakeOverBlocker.check(session: session, status: status, isGuardInstalled: isGuardInstalled, hasHostedSession: false) {
				// Our exit or repair checkpoint can reset the quiet period. Recheck all owners after it.
				if blocker == .settling && waitForCheckpoint {
					try await Task.sleep(for: .seconds(SessionStatusRules.quietPeriod))
					return try await checkedSession(id, takingOver: takingOver, recovering: recovering, waitForCheckpoint: false)
				}
				throw ContinuationRefusal(reason: blocker.message)
			}
			return session
		}

		private func launch(_ hosted: HostedSession, _ configuration: CLIConfiguration) {
			add(hosted)
			Task { await hosted.run(CLIDriver(configuration: configuration)) }
		}
	}
#endif
