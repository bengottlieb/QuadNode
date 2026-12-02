import SwiftUI
import QuadSessions

extension Workspace {
	/// Sessions saved only under another account keep the button, so clicking it can explain why it won't open.
	func desktopSessionID(for session: SessionSummary) -> String? {
		if session.provider == .claude, DesktopAppLink.otherAccountProfile(cliSessionId: session.rawID, index: desktopSessions) != nil { return session.rawID }
		return DesktopAppLink.destinations(for: session, index: desktopSessions).isEmpty ? nil : session.rawID
	}

	func desktopSessionID(for hosted: HostedSession) -> String? {
		guard let id = hosted.sessionId else { return nil }
		if let summary = allSessions.first(where: { $0.provider == .claude && $0.rawID == id }) {
			return desktopSessionID(for: summary)
		}
		if DesktopAppLink.otherAccountProfile(cliSessionId: id, index: desktopSessions) != nil { return id }
		return DesktopAppLink.destinations(cliSessionId: id, index: desktopSessions).isEmpty ? nil : id
	}

	var selectedDesktopSessionID: String? {
		if let session = selectedSession { return desktopSessionID(for: session) }
		return selectedHostedSession.flatMap(desktopSessionID(for:))
	}

	func openInDesktopApp(sessionID: String, openURL: OpenURLAction) async {
		do {
			async let saved = store.desktopSessions()
			let records = try await store.liveSessions()
			let index = await saved
			#if os(macOS)
				let choices = try await DesktopAppOpener.open(sessionID: sessionID, records: records, index: index)
			#else
				let liveIDs = Set(records.filter { $0.sessionId == sessionID }.compactMap(\.hostSessionId))
					.filter { DesktopAppLink.url(hostSessionId: $0) != nil }
				let liveChoices = liveIDs.sorted().flatMap { id in
					DesktopAppLink.destinations(cliSessionId: sessionID, hostSessionId: id, index: index)
				}
				let choices = liveChoices.isEmpty ? DesktopAppLink.destinations(cliSessionId: sessionID, index: index) : liveChoices
				if choices.isEmpty, let profile = DesktopAppLink.otherAccountProfile(cliSessionId: sessionID, index: index) {
					throw DesktopAppLink.OtherAccountError(profile: profile)
				}
			#endif
			guard let first = choices.first else { return }
			if choices.allSatisfy({ $0.url == first.url }) {
				openDesktopLink(first.url, openURL: openURL)
			} else {
				desktopChoices = choices
			}
		} catch {
			desktopOpenError = error.localizedDescription
		}
	}

	func openDesktopLink(_ url: URL, openURL: OpenURLAction) {
		openURL(url) { @Sendable accepted in
			guard !accepted else { return }
			Task { @MainActor in
				self.desktopOpenError = "No application opened the session link."
			}
		}
	}
}

/// Hidden for sessions without a desktop ID. The Session menu keeps its item visible and disabled.
public struct ShowInDesktopAppButton: View {
	let workspace: Workspace
	let sessionID: String?
	let disablesWhenUnavailable: Bool
	@Environment(\.openURL) private var openURL

	public init(workspace: Workspace, session: SessionSummary?) {
		self.init(workspace: workspace, sessionID: session.flatMap(workspace.desktopSessionID(for:)))
	}

	init(workspace: Workspace, sessionID: String?, disablesWhenUnavailable: Bool = false) {
		self.workspace = workspace
		self.sessionID = sessionID
		self.disablesWhenUnavailable = disablesWhenUnavailable
	}

	public var body: some View {
		if sessionID != nil || disablesWhenUnavailable {
			Button("Open in Desktop App", systemImage: "macwindow") {
				if let sessionID { Task { await workspace.openInDesktopApp(sessionID: sessionID, openURL: openURL) } }
			}
			.disabled(sessionID == nil)
			.help("Bring this session to the front in the desktop app")
		}
	}
}
