import Foundation
import SharedSettings

/// "Show in menu bar": whether the menu bar item (`NeedsYouMenuBar`) with the sessions needing you is shown (on by default).
public struct ShowsMenuBarItemSetting: SettingsKey {
	public static let defaultValue = true
}
