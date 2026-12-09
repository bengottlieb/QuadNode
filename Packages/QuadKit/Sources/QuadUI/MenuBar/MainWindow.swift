#if os(macOS)
	import AppKit
	import SwiftUI

	/// The main window's scene id (the app's `WindowGroup`), so the menu bar item can find it or open it again.
	public enum MainWindow {
		public static let id = "main"

		/// Brings an open main window to the front (restoring it from the Dock), else opens one, and activates the app.
		@MainActor static func bringToFront(openWindow: OpenWindowAction) {
			if let window = NSApp.windows.first(where: isMainWindow) {
				if window.isMiniaturized { window.deminiaturize(nil) }
				window.makeKeyAndOrderFront(nil)
			} else {
				openWindow(id: id)
			}
			NSApp.activate()
		}

		/// SwiftUI names a scene's windows after its id ("main-AppWindow-1"); a closed one isn't visible.
		@MainActor private static func isMainWindow(_ window: NSWindow) -> Bool {
			(window.isVisible || window.isMiniaturized) && window.identifier?.rawValue.hasPrefix(id) == true
		}
	}
#endif
