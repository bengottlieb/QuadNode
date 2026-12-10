import SwiftUI

extension View {
	/// The one card surface: the background, a hairline separator stroke and the outer corner radius
	/// (`CornerRadius.outer`). `emphasis` strokes the edge in a colour instead, e.g. `.cardSurface(emphasis: .failure)`
	/// for an error or `.needsYou` for an approval. Pad the content before applying it.
	func cardSurface(emphasis: Color? = nil) -> some View {
		modifier(CardSurface(emphasis: emphasis))
	}
}

struct CardSurface: ViewModifier {
	let emphasis: Color?
	@CornerRadius(.outer) private var cornerRadius

	func body(content: Content) -> some View {
		content
			.background(.background, in: .rect(cornerRadius: cornerRadius))
			.overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(stroke))
	}

	private var stroke: AnyShapeStyle {
		emphasis.map { AnyShapeStyle($0.opacity(0.6)) } ?? AnyShapeStyle(.separator)
	}
}
