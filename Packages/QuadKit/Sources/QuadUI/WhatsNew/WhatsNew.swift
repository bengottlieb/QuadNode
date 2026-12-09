import Foundation
import Observation
import SharedSettings

/// What the What's New window shows: once automatically after an update (`showIfUpdated`), or every version's notes
/// from the app menu (`showAll`). The app opens the window (`windowID`) after either.
@MainActor @Observable public final class WhatsNew {
	/// The window's scene id.
	public static let windowID = "whatsNew"
	/// The Markdown the window shows; every version's notes until something else is chosen.
	public private(set) var markdown: String
	let notes: WhatsNewNotes
	/// The launch check ran (once per app run, however many main windows open).
	private var didCheck = false

	public convenience init() {
		self.init(notes: .bundled)
	}

	init(notes: WhatsNewNotes) {
		self.notes = notes
		markdown = WhatsNewNotes.markdown(notes.sections)
	}

	/// Every version's notes.
	public func showAll() {
		markdown = WhatsNewNotes.markdown(notes.sections)
	}

	/// At launch, once per run: true when this version is newer than the last seen (never on the very first launch) and
	/// has notes since it, which are then the window's content.
	public func showIfUpdated(currentVersion: String = WhatsNew.appVersion) -> Bool {
		guard !didCheck else { return false }
		didCheck = true
		let launch = WhatsNewLaunch(current: currentVersion, lastSeen: LastSeenWhatsNewVersionSetting.sharedValue, notes: notes)
		if let record = launch.record { LastSeenWhatsNewVersionSetting.sharedValue = record }
		guard let after = launch.showAfter else { return false }
		markdown = WhatsNewNotes.markdown(notes.sections(after: after))
		return true
	}

	/// The app's marketing version (`CFBundleShortVersionString`).
	public static var appVersion: String {
		Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
	}
}
