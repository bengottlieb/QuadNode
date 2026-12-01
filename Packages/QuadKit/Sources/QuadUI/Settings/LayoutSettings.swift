import Foundation
import SharedSettings

// Window layout state kept in user defaults (app-wide), so it survives a quit whatever the system's window-restoration setting.

/// The sidebar's collapsed projects and branches, as `SidebarExpansion.stored`.
struct SidebarCollapsedSetting: SettingsKey {
	static let defaultValue = ""
}

/// The sidebar filter's collection, tags and automation visibility, as `SidebarFilterStorage.stored`.
struct SidebarFilterSetting: SettingsKey {
	static let defaultValue = ""
}

/// Whether the status board replaces the detail pane.
public struct ShowsBoardSetting: SettingsKey {
	public static let defaultValue = false
}

/// Whether the status inspector is shown.
public struct ShowsInspectorSetting: SettingsKey {
	public static let defaultValue = false
}
