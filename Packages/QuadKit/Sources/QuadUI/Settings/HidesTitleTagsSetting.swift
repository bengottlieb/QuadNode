import Foundation
import QuadModels
import SharedSettings

/// "Hide tags at the start of session titles": shows `[M3S] Fix the login bug` as `Fix the login bug` wherever a
/// session's title names it (rows, board cards, window titles). Display only; off by default.
struct HidesTitleTagsSetting: SettingsKey {
	static let defaultValue = false
}

extension String {
	/// The session title as shown: without its leading tags when `hidingTags`.
	func sessionTitle(hidingTags: Bool) -> String {
		hidingTags ? withoutLeadingTags : self
	}
}
