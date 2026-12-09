import SwiftUI
import QuadSessions

/// The Mac a remote session is on, as a capsule beside its title, in the colour that Mac picked (dimmed while it isn't
/// connected), else indigo, grey while it isn't connected.
struct NodeBadge: View {
	let remote: RemoteSession

	var body: some View {
		SessionBadge(title: remote.nodeName, color: remote.badgeColor)
			.lineLimit(1)
			.help(help)
	}

	/// Where it runs, then that Mac's load as it last published it.
	private var help: String {
		let place = remote.isConnected ? "Running on \(remote.nodeName)" : "On \(remote.nodeName), last seen \(remote.receivedAt.formatted(.relative(presentation: .named))). Its status may be out of date."
		guard let load = remote.load?.statusText() else { return place }
		return "\(place)\n\(load)"
	}
}

extension RemoteSession {
	var badgeColor: Color {
		guard let color = node.color?.color else { return isConnected ? .indigo : .secondary }
		return isConnected ? color : color.opacity(0.6)
	}
}

/// "Last seen 5 min ago" (ticking) while a remote session's Mac isn't connected, or "Asleep since 3:15 PM" when it said
/// it was going to sleep; nothing while it's connected.
struct NodeLastSeen: View {
	let remote: RemoteSession

	var body: some View {
		if !remote.isConnected, remote.power?.asleepSince != nil, let asleep = remote.power?.statusText() {
			Text(asleep)
				.help("\(remote.nodeName) went to sleep; this is the status it last sent")
		} else if !remote.isConnected {
			TimelineView(.everyMinute) { context in
				Text("Last seen \(ElapsedText.text(since: remote.receivedAt, now: context.date)) ago")
			}
			.help("\(remote.nodeName) isn't connected; this is the status it last sent")
		}
	}
}
