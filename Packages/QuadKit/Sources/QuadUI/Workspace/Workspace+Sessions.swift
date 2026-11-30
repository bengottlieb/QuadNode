import Foundation
import QuadSessions

/// The stored-session list: loading and live refresh.
extension Workspace {
	public func refresh() async {
		isLoading = true
		defer { isLoading = false }
		await metadata.load()
		do {
			sessions = try await store.sessions()
			resolveProjects()
			let desktopIds = await store.desktopSessionIds()
			if desktopIds != desktopSessionIds { desktopSessionIds = desktopIds }
			loadError = nil
			await refreshStatuses()
		} catch {
			loadError = error.localizedDescription
		}
	}

	/// Refreshes the list whenever the store reports a change, until the calling task is cancelled.
	public func watchChanges() async {
		for await _ in store.changes() {
			await refresh()
		}
	}
}

extension SessionSummary {
	var displayTitle: String { title ?? lastPrompt ?? String(id.prefix(8)) }
}
