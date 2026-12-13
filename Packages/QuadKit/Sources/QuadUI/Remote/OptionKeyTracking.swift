import SwiftUI

extension View {
	/// Keeps `isHeld` true while ⌥ is down (macOS; iOS has no use for it here and SwiftUI offers no tracking there).
	func tracksOptionKey(_ isHeld: Binding<Bool>) -> some View {
		#if os(macOS)
			onModifierKeysChanged(mask: .option, initial: true) { _, keys in isHeld.wrappedValue = keys.contains(.option) }
		#else
			self
		#endif
	}
}
