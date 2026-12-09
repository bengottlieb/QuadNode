import SwiftUI

/// QuadNode ▸ What's New…, after About: every version's notes in the What's New window.
public struct WhatsNewCommands: Commands {
	let whatsNew: WhatsNew
	@Environment(\.openWindow) private var openWindow

	public init(whatsNew: WhatsNew) {
		self.whatsNew = whatsNew
	}

	public var body: some Commands {
		CommandGroup(after: .appInfo) {
			Button("What’s New…") {
				whatsNew.showAll()
				openWindow(id: WhatsNew.windowID)
			}
		}
	}
}
