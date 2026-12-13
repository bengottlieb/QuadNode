import SwiftUI
import QuadSessions

extension StatusText {
	/// A session's state in its window's subtitle: what it's doing or waiting for (the compact label), else the lane's
	/// name (the first line of `rowSymbolHelp`).
	static func windowStatus(_ status: SessionProcessStatus?, lane: SessionBoardStatus, now: Date) -> String {
		guard let status, status.phase != .inactive else { return lane.displayName }
		return compact(status, now: now) ?? status.phase.displayName
	}

	/// The window's subtitle: where the session is (its folder, or its Mac) and its state.
	static func windowSubtitle(_ location: String, status: String) -> String {
		[location, status].filter { !$0.isEmpty }.joined(separator: " · ")
	}
}

/// Sets a session screen's subtitle to `location · state`, reading the status in its own body so a status change
/// re-renders only this, not the transcript beneath it.
struct SessionWindowSubtitle: ViewModifier {
	let location: String
	let workspace: Workspace?
	let session: SessionSummary?
	let hosted: HostedSession?

	func body(content: Content) -> some View {
		content.navigationSubtitle(StatusText.windowSubtitle(location, status: statusText ?? ""))
	}

	private var statusText: String? {
		guard let workspace else { return nil }
		if let hosted {
			let status = workspace.status(for: hosted)
			return hosted.exitError == nil ? StatusText.windowStatus(status, lane: SessionBoardStatus(phase: status.phase), now: .now) : "Exited"
		}
		guard let session else { return nil }
		return StatusText.windowStatus(workspace.status(for: session), lane: workspace.sidebarLane(for: session), now: .now)
	}
}

extension View {
	func sessionWindowSubtitle(_ location: String, workspace: Workspace?, session: SessionSummary? = nil, hosted: HostedSession? = nil) -> some View {
		modifier(SessionWindowSubtitle(location: location, workspace: workspace, session: session, hosted: hosted))
	}
}
