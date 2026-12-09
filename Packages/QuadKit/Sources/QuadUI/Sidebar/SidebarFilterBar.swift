import SwiftUI
import QuadSessions

/// Above the session list: the smart collection menu (or, while Open Quickly's project filter replaces the collection,
/// that filter's chip in its place), toggleable tag chips (AND-ed), a clear button and the sort menu; below them, on a row
/// of its own while it's set, the node filter's chip.
struct SidebarFilterBar: View {
	let workspace: Workspace
	@ScaledMetric private var verticalInset = 6

	var body: some View {
		VStack(alignment: .leading, spacing: verticalInset) {
			HStack {
				if let projectIDs = workspace.filter.projectIDs {
					ProjectFilterChip(workspace: workspace, projectIDs: projectIDs)
				} else {
					CollectionMenu(workspace: workspace)
				}
				AttentionIndicator(attention: workspace.listAttention)
				ScrollView(.horizontal) {
					HStack {
						ForEach(workspace.filterTags, id: \.self) { tag in
							TagChip(workspace: workspace, tag: tag)
						}
					}
				}
				.scrollIndicators(.never)
				if workspace.hasNarrowingFilter {
					Button("Clear Filters", systemImage: "xmark.circle.fill") { workspace.clearNarrowingFilter() }
						.labelStyle(.iconOnly)
						.buttonStyle(.borderless)
						.foregroundStyle(.secondary)
						.help("Back to Active sessions, no tags, project or Mac (keeps the search)")
				}
				SessionSortMenu(workspace: workspace)
			}
			if let nodeID = workspace.filter.nodeID {
				NodeFilterChip(workspace: workspace, nodeID: nodeID)
			}
		}
		.controlSize(.small)
		.padding(.horizontal)
		.padding(.vertical, verticalInset)
	}
}

/// Picks one smart collection (or all sessions); each item shows how many sessions it would list.
struct CollectionMenu: View {
	@Bindable var workspace: Workspace

	var body: some View {
		let current = workspace.filter.collection
		Menu {
			Picker("Show", selection: $workspace.filter.collection) {
				Label("All Sessions", systemImage: "tray.full")
					.badge(workspace.count(in: nil))
					.tag(SmartCollection?.none)
				ForEach(SmartCollection.builtIn) { collection in
					Label(collection.displayName, systemImage: collection.symbolName)
						.badge(workspace.count(in: collection))
						.tag(Optional(collection))
				}
			}
			.pickerStyle(.inline)
			Divider()
			Toggle("Show Automation Sessions", isOn: $workspace.showsAutomationSessions)
		} label: {
			Label(current?.displayName ?? "All", systemImage: current?.symbolName ?? "tray.full")
		}
		.fixedSize()
		.help("Show a smart collection")
	}
}

/// A tag filter toggle showing how many sessions would match with it selected.
struct TagChip: View {
	let workspace: Workspace
	let tag: String

	var body: some View {
		Toggle(isOn: Binding { workspace.filter.tags.contains(tag) } set: { _ in workspace.toggleFilterTag(tag) }) {
			Text("\(tag) \(workspace.count(withTag: tag))")
		}
		.toggleStyle(.button)
		.fixedSize()
		.help("Only sessions tagged \(tag)")
	}
}
