import Foundation
import SharedSettings

/// The last app version whose What's New the user has seen (or that was first launched); "" before the first launch.
struct LastSeenWhatsNewVersionSetting: SettingsKey {
	static let defaultValue = ""
}

/// What launching a version does: which notes to show automatically, and which version to record as seen.
struct WhatsNewLaunch: Equatable {
	/// Show the sections after this version; nil shows nothing.
	var showAfter: String?
	/// The new value for the last seen version; nil leaves it.
	var record: String?

	/// The very first launch records the version and shows nothing; a newer version than the last seen shows the notes
	/// since that one (only if there are any) and records it; the same or an older version does nothing.
	init(current: String, lastSeen: String, notes: WhatsNewNotes) {
		guard !current.isEmpty else { return }
		guard !lastSeen.isEmpty else {
			record = current
			return
		}
		guard AppVersion(current) > AppVersion(lastSeen) else { return }
		record = current
		if !notes.sections(after: lastSeen).isEmpty { showAfter = lastSeen }
	}
}
