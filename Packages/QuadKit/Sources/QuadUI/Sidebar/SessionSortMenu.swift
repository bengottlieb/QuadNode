import SwiftUI
import QuadSessions
import SharedSettings

/// Sort By (Recent / Alphabetical) and Group By (Project / Session) for the session list; grouping by session applies
/// only when sorting by recent; and Local Only, which lists only this Mac's sessions (`SessionFilter.isLocalOnly`).
struct SessionSortMenu: View {
	let workspace: Workspace
	@Setting(SidebarSortOrderSetting.self) private var sortOrder
	@Setting(SidebarGroupingSetting.self) private var grouping

	var body: some View {
		Menu {
			Picker("Sort By", selection: $sortOrder) {
				Text("Recent").tag(SessionSortOrder.recent)
				Text("Alphabetical").tag(SessionSortOrder.alphabetical)
			}
			.pickerStyle(.inline)
			Divider()
			Picker("Group By", selection: $grouping) {
				Text("Project").tag(SessionGrouping.project)
				Text("Session").tag(SessionGrouping.session)
			}
			.pickerStyle(.inline)
			.disabled(sortOrder == .alphabetical)
			Divider()
			Toggle("Local Only", isOn: Binding { workspace.filter.isLocalOnly } set: { workspace.setLocalOnly($0) })
		} label: {
			Label("Sort", systemImage: "arrow.up.arrow.down")
				.labelStyle(.iconOnly)
		}
		.menuIndicator(.hidden)
		.fixedSize()
		.help("Sort and group the session list, or show only this Mac’s sessions")
	}
}
