import SwiftUI

/// The app's two corner radii, scaled with Dynamic Type the way `@ScaledMetric` is:
/// `@CornerRadius(.inner) private var cornerRadius` for what sits inside a card (code, output, diffs, thumbnails),
/// `@CornerRadius(.outer)` for cards, lanes, the composer and message bubbles. Use these, not a per-file radius.
@propertyWrapper struct CornerRadius: DynamicProperty {
	enum Step {
		case inner, outer

		/// The radius at the default text size.
		var base: CGFloat {
			switch self {
			case .inner: 6
			case .outer: 10
			}
		}
	}

	@ScaledMetric private var value: CGFloat

	init(_ step: Step) {
		_value = ScaledMetric(wrappedValue: step.base)
	}

	var wrappedValue: CGFloat { value }
}
