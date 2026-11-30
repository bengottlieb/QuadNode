import SwiftUI

/// A Settings section another window asked to show (e.g. the Continue in QuadNode bar's "Guard not installed" link). The Settings
/// screen scrolls to it, highlights it briefly and clears it. In memory, shared by the app's scenes.
@MainActor @Observable public final class SettingsFocus {
	public enum Target: Hashable, Sendable {
		case conversationGuard
	}

	public static let shared = SettingsFocus()
	public var target: Target?
}

#if os(macOS)
	/// Opens Settings at `target`: a link-styled button whose label is `title`.
	struct OpenSettingsLink: View {
		let title: String
		let target: SettingsFocus.Target
		@Environment(\.openSettings) private var openSettings

		var body: some View {
			Button {
				SettingsFocus.shared.target = target
				openSettings()
			} label: {
				Label(title, systemImage: "gearshape")
			}
			.buttonStyle(.link)
			.help("Open Settings")
		}
	}
#endif
