import Foundation

extension Workspace {
	/// Starts the loops that keep the workspace current for the app's lifetime, whatever windows are open (the menu bar
	/// item and Dock tile read it with the main window closed): the session list and its changes, Codex history, other
	/// Macs' sessions, pending changes on activation, and statuses. Once per workspace; later calls do nothing.
	public func startBackgroundWork() {
		guard backgroundWork.isEmpty else { return }
		backgroundWork = [
			Task {
				await refresh()
				await watchChanges()
			},
			Task { await refreshCodexHistory() },
			Task { await watchRemoteNodes() },
			Task { await watchAppActivation() },
			Task { await watchStatuses() },
		]
	}
}
