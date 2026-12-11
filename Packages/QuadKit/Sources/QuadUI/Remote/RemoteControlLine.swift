import SwiftUI

/// One short line above the remote composer: where a prompt goes, or why the last command didn't go through.
struct RemoteControlLine: View {
	let text: String
	let systemImage: String

	var body: some View {
		Label(text, systemImage: systemImage)
			.font(.callout)
			.foregroundStyle(.secondary)
			.frame(maxWidth: .infinity, alignment: .leading)
			.padding([.horizontal, .top])
	}
}
