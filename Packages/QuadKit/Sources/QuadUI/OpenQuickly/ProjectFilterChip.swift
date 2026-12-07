import SwiftUI
import QuadSessions

/// The filter bar's chip for Open Quickly's project filter, in the collection menu's place: the project (or
/// "N Projects" while a preview matches several), its name truncating in the middle when the sidebar is narrow;
/// clicking it removes the filter, bringing the collection menu back.
struct ProjectFilterChip: View {
	let workspace: Workspace
	let projectIDs: Set<String>

	var body: some View {
		let project = projectIDs.count == 1 ? projectIDs.first.flatMap(workspace.listedProject(id:)) : nil
		Button {
			workspace.filter.projectIDs = nil
		} label: {
			// No `Label`: the filter bar's small controls would show it icon-only.
			HStack {
				Image(systemName: project?.symbolName ?? "shippingbox")
				Text(project?.displayName ?? (projectIDs.count == 1 ? "1 Project" : "\(projectIDs.count) Projects"))
					.truncationMode(.middle)
				Image(systemName: "xmark")
					.imageScale(.small)
					.accessibilityHidden(true)
			}
			.lineLimit(1)
		}
		.buttonStyle(.bordered)
		.layoutPriority(1)
		.help("Remove the project filter (shows the collection again)")
		.accessibilityLabel("Remove Project Filter: \(project?.displayName ?? "\(projectIDs.count) Projects")")
		.accessibilityIdentifier("projectFilterChip")
	}
}
