import SwiftUI
import QuadSessions

/// The Mac a remote session is on, as a capsule beside its title; grey while that Mac isn't connected.
struct NodeBadge: View {
	let remote: RemoteSession

	var body: some View {
		SessionBadge(title: remote.nodeName, color: remote.isConnected ? .indigo : .secondary)
			.lineLimit(1)
			.help(help)
	}

	private var help: String {
		guard !remote.isConnected else { return "Running on \(remote.nodeName)" }
		return "On \(remote.nodeName), last seen \(remote.receivedAt.formatted(.relative(presentation: .named))). Its status may be out of date."
	}
}

/// "Last seen 5 min ago" (ticking) while a remote session's Mac isn't connected; nothing while it is.
struct NodeLastSeen: View {
	let remote: RemoteSession

	var body: some View {
		if !remote.isConnected {
			Text("Last seen \(Text(remote.receivedAt, style: .relative)) ago")
				.help("\(remote.nodeName) isn't connected; this is the status it last sent")
		}
	}
}
