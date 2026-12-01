import SwiftUI
#if os(macOS)
	import AppKit
#else
	import UIKit
#endif

/// Puts a session's title on the clipboard as plain text.
struct CopySessionTitleButton: View {
	let title: String

	var body: some View {
		Button("Copy Session Title", systemImage: "doc.on.doc") {
			#if os(macOS)
				NSPasteboard.general.clearContents()
				NSPasteboard.general.setString(title, forType: .string)
			#else
				UIPasteboard.general.string = title
			#endif
		}
	}
}
