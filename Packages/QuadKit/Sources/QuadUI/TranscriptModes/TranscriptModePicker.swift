import SwiftUI
import QuadModels

/// The toolbar pop-up choosing a session's transcript view: "Use Default (…)" or one of the modes.
struct TranscriptModePicker: View {
	@Binding var override: TranscriptMode?
	let defaultMode: TranscriptMode

	var body: some View {
		let mode = override ?? defaultMode
		Menu {
			Picker("Transcript View", selection: $override) {
				Text("Use Default (\(defaultMode.displayName))").tag(TranscriptMode?.none)
				Divider()
				ForEach(TranscriptMode.allCases) { mode in
					Label(mode.displayName, systemImage: mode.systemImage).tag(TranscriptMode?.some(mode))
				}
			}
			.pickerStyle(.inline)
		} label: {
			Label(mode.displayName, systemImage: mode.systemImage)
		}
		.help("Transcript view: \(mode.displayName)")
	}
}
