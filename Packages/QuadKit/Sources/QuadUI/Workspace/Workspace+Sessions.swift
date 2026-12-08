import Foundation
import QuadSessions

/// The stored-session list: loading and live refresh.
extension Workspace {
	public func refresh() async {
		isLoading = true
		defer { isLoading = false }
		await metadata.load()
		do {
			let desktop = await store.desktopSessions()
			if desktop != desktopSessions { desktopSessions = desktop }
			let parents = DesktopAppLink.parentIDs(index: desktop)
			let local = try await store.sessions().map { session in
				var session = session
				session.isArchived = DesktopAppLink.isArchived(for: session, index: desktop)
				if session.provider == .claude { session.parentID = parents[session.rawID] }
				return session
			}
			replaceSessions(from: .claude, with: local)
			loadError = nil
			await refreshStatuses()
		} catch {
			loadError = error.localizedDescription
		}
	}

	/// OpenAI history changes independently of the file store. Read it at launch and on explicit refresh.
	public func refreshCodexHistory() async {
		guard let codexHistory, !isLoadingCodexHistory else { return }
		isLoadingCodexHistory = true
		defer { isLoadingCodexHistory = false }
		do {
			let history = try await codexHistory.sessions()
			replaceSessions(from: .codex, with: history)
			codexHistoryError = nil
		} catch is CancellationError {
			return
		} catch {
			codexHistoryError = error.localizedDescription
		}
	}

	func replaceSessions(from provider: SessionProvider, with updated: [SessionSummary]) {
		let other = allSessions.filter { $0.provider != provider }
		allSessions = (other + updated).sorted { $0.modified != $1.modified ? $0.modified > $1.modified : $0.id < $1.id }
		updateVisibleSessions()
	}

	/// Keep every browsing surface on the same list, including selection restoration and the Dock. Each listed session
	/// carries its hidden flag from the metadata, which the status rules read (`SessionSummary.waitsOnAsk`), and a session
	/// moved here the folder it continues in (`SessionMetadata.movedIn`) instead of the other Mac's.
	func updateVisibleSessions() {
		let listed = showsOwnSessionsFromOtherNodes ? allSessions : withoutRemoteCopiesOfLocalSessions(allSessions)
		sessions = (showsAutomationSessions ? listed : listed.filter { !$0.isAutomation }).map { session in
			var session = session
			let metadata = metadata.metadata(for: session.id)
			session.isHidden = metadata.isHidden
			if let movedIn = metadata.movedIn, !session.isRemote { session.cwd = movedIn.workingDirectory }
			return session
		}
		if !showsAutomationSessions, case .session(let id) = selection,
		   let hidden = allSessions.first(where: { $0.id == id && $0.isAutomation }) {
			selection = hostedSession(for: hidden).map { .hosted($0.id) }
		}
		resolveProjects()
		updateLocalProjectIdentities()
	}

	/// Refreshes the list whenever the store reports a change, until the calling task is cancelled.
	public func watchChanges() async {
		for await _ in store.changes() {
			await refresh()
		}
	}
}

extension SessionProvider {
	var displayName: String {
		switch self {
		case .claude: "Anthropic"
		case .codex: "OpenAI"
		case .remote: "Another Mac"
		}
	}
}

extension SessionSummary {
	var displayTitle: String { title ?? lastPrompt ?? String(rawID.prefix(8)) }

	/// The provider running the session: a remote session's agent on its node (or the name that node gave it).
	var agentName: String {
		guard let remote else { return provider.displayName }
		return remote.agent?.displayName ?? remote.session.provider
	}
}
