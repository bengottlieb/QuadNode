import SwiftUI
#if os(macOS)
	import AppKit
#else
	import UIKit
#endif

/// Under the agent's reply that ends a turn: copy the reply's text, and when it was sent ("44 minutes ago").
struct ReplyFooter: View {
	let text: String
	let date: Date?
	@State private var copied = false

	var body: some View {
		HStack {
			Button("Copy", systemImage: copied ? "checkmark" : "doc.on.doc", action: copy)
				.labelStyle(.iconOnly)
				.buttonStyle(.borderless)
				.help("Copy the reply")
			if let date {
				TimelineView(.everyMinute) { _ in
					Text(date.formatted(.relative(presentation: .named)).capitalizedFirst)
				}
			}
		}
		.font(.caption)
		.foregroundStyle(.secondary)
		.task(id: copied) {
			guard copied else { return }
			try? await Task.sleep(for: .seconds(1.5))
			copied = false
		}
	}

	private func copy() {
		#if os(macOS)
			NSPasteboard.general.clearContents()
			NSPasteboard.general.setString(text, forType: .string)
		#else
			UIPasteboard.general.string = text
		#endif
		copied = true
	}
}
