import Foundation
import SharedSettings

/// "Dock icon shows": whether other Macs' working sessions animate the Dock tile too (true, the default) or only this
/// Mac's sessions count (`Workspace.dockConstellation`). The needs-you badge is this Mac's own either way.
struct DockShowsAllMacsSetting: SettingsKey {
	static let defaultValue = true
}
