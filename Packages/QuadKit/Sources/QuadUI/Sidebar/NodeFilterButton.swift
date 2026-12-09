import SwiftUI
import QuadSessions

/// A remote session's Mac capsule in the sidebar, as a button: filters the list to that Mac's sessions, or removes the
/// filter when it's already on that Mac. Plain style, so it looks like the label; the click doesn't select the row.
struct NodeFilterButton: View {
	let remote: RemoteSession
	let workspace: Workspace

	var body: some View {
		let isFiltered = workspace.filter.nodeID == remote.node.id
		Button {
			workspace.toggleNodeFilter(remote.node.id)
		} label: {
			SessionBadge(title: remote.nodeName, color: remote.badgeColor)
				.lineLimit(1)
		}
		.buttonStyle(.plain)
		.help(isFiltered ? "Show every Mac’s sessions" : "Show only \(remote.nodeName)’s sessions")
		.accessibilityLabel(isFiltered ? "Show Every Mac’s Sessions" : "Show Only \(remote.nodeName)’s Sessions")
		.accessibilityIdentifier("nodeFilterButton")
	}
}

/// The filter bar's chip for the node filter, on its own row under the bar: the Mac's name (with its colour's swatch when it
/// picked one, truncating when the sidebar is narrow), toggled on; clicking it removes the filter.
struct NodeFilterChip: View {
	let workspace: Workspace
	let nodeID: String

	var body: some View {
		let node = workspace.knownNode(id: nodeID)
		let name = node.map { $0.name.isEmpty ? "Unnamed Mac" : $0.name } ?? "Other Mac"
		Toggle(isOn: Binding { true } set: { _ in workspace.filter.nodeID = nil }) {
			HStack {
				if let color = node?.color?.color {
					Image(systemName: "circle.fill")
						.foregroundStyle(color)
						.imageScale(.small)
						.accessibilityHidden(true)
				}
				Text(name)
					.truncationMode(.tail)
				Image(systemName: "xmark")
					.imageScale(.small)
					.accessibilityHidden(true)
			}
			.lineLimit(1)
		}
		.toggleStyle(.button)
		.tint(node?.color?.color)
		.help("Only sessions on \(name); click to show every Mac’s")
		.accessibilityLabel("Remove Mac Filter: \(name)")
		.accessibilityIdentifier("nodeFilterChip")
	}
}
