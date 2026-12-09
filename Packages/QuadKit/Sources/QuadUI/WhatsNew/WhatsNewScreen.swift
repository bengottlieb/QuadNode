import SwiftUI

/// The What's New window's content: the release notes, with a Done button that closes the window.
public struct WhatsNewScreen: View {
	let whatsNew: WhatsNew
	@Environment(\.dismissWindow) private var dismissWindow
	@ScaledMetric private var width = 480
	@ScaledMetric private var height = 420

	public init(whatsNew: WhatsNew) {
		self.whatsNew = whatsNew
	}

	public var body: some View {
		VStack(alignment: .leading) {
			Text("What’s New")
				.font(.title)
				.fontWeight(.bold)
			ScrollView {
				MarkdownView(text: whatsNew.markdown)
			}
			HStack {
				Spacer()
				Button("Done") { dismissWindow(id: WhatsNew.windowID) }
					.keyboardShortcut(.defaultAction)
			}
		}
		.padding()
		.frame(minWidth: width, idealWidth: width, minHeight: height, idealHeight: height)
	}
}

/// On a main window: checks once per app run whether this version has news, and opens the What's New window if so.
public struct WhatsNewLaunchCheck: ViewModifier {
	let whatsNew: WhatsNew
	@Environment(\.openWindow) private var openWindow

	public init(whatsNew: WhatsNew) {
		self.whatsNew = whatsNew
	}

	public func body(content: Content) -> some View {
		content
			.task {
				if whatsNew.showIfUpdated() { openWindow(id: WhatsNew.windowID) }
			}
	}
}
