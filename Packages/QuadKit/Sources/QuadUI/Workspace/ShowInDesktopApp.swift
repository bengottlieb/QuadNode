import SwiftUI
import QuadSessions

extension Workspace {
	/// The link that shows `session` in the desktop app; nil when the desktop app doesn't know it (terminal sessions,
	/// QuadNode's own).
	public func desktopAppURL(for session: SessionSummary) -> URL? {
		DesktopAppLink.hostSessionId(for: session, index: desktopSessionIds).flatMap(DesktopAppLink.url(hostSessionId:))
	}
}

/// Brings the session's conversation to the front in the desktop app. Hidden when the desktop app doesn't know the
/// session, unless `disablesWhenUnavailable` (menu bar items stay, disabled).
public struct ShowInDesktopAppButton: View {
	let url: URL?
	var disablesWhenUnavailable = false
	@Environment(\.openURL) private var openURL

	public init(url: URL?, disablesWhenUnavailable: Bool = false) {
		self.url = url
		self.disablesWhenUnavailable = disablesWhenUnavailable
	}

	public var body: some View {
		if url != nil || disablesWhenUnavailable {
			Button("Open in Desktop App", systemImage: "macwindow") {
				if let url { openURL(url) }
			}
			.disabled(url == nil)
			.help("Bring this conversation to the front in the desktop app")
		}
	}
}
