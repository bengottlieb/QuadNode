import SwiftUI

extension View {
	/// The one surface for what sits inside a card (tool output, diffs, code blocks, image placeholders): a quiet fill
	/// and the inner corner radius (`CornerRadius.inner`), no stroke of its own, so it never draws a second border
	/// inside `cardSurface`. Pad the content before applying it.
	func insetSurface() -> some View {
		modifier(InsetSurface())
	}
}

struct InsetSurface: ViewModifier {
	@CornerRadius(.inner) private var cornerRadius

	func body(content: Content) -> some View {
		content.background(.fill.quaternary, in: .rect(cornerRadius: cornerRadius))
	}
}
