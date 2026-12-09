import Foundation
import QuadSessions
import SharedSettings

// Window layout state kept in user defaults (app-wide), so it survives a quit whatever the system's window-restoration setting.

/// The sidebar's collapsed projects and branches, as `SidebarExpansion.stored`.
struct SidebarCollapsedSetting: SettingsKey {
	static let defaultValue = ""
}

/// The sidebar filter's collection, tags, Local Only and automation visibility, as `SidebarFilterStorage.stored`.
struct SidebarFilterSetting: SettingsKey {
	static let defaultValue = ""
}

/// The session list's Sort By choice (an unknown stored value reads as the default).
struct SidebarSortOrderSetting: SettingsKey {
	static let defaultValue = SessionSortOrder.recent
}

/// The session list's Group By choice; applies only when sorting by recent (an unknown stored value reads as the default).
struct SidebarGroupingSetting: SettingsKey {
	static let defaultValue = SessionGrouping.project
}

/// Whether the status board replaces the detail pane.
public struct ShowsBoardSetting: SettingsKey {
	public static let defaultValue = false
}

/// Whether the status inspector is shown.
public struct ShowsInspectorSetting: SettingsKey {
	public static let defaultValue = false
}
