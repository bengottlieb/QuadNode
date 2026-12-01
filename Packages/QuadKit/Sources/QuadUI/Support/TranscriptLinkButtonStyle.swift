import SwiftUI

extension View {
	func transcriptLinkButtonStyle() -> some View {
		#if os(macOS)
			buttonStyle(.link)
		#else
			buttonStyle(.borderless)
		#endif
	}
}
