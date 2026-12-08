import SwiftUI

/// A date relative to now ("7 seconds ago", "5 minutes ago", "yesterday"), kept current by SwiftUI itself: it re-renders
/// exactly when the text changes (every second under a minute, on the minute under an hour, and so on), with no timer.
/// Same wording as `.relative(presentation:unitsStyle:)`; a date in the future (another Mac's clock) reads "in 7 seconds".
struct RelativeTimeText: View {
	let date: Date
	var presentation: Date.AnchoredRelativeFormatStyle.Presentation = .named
	var unitsStyle: Date.AnchoredRelativeFormatStyle.UnitsStyle = .wide
	/// `.beginningOfSentence` for "Yesterday" when the text starts a line.
	var capitalization: FormatStyleCapitalizationContext = .unknown

	var body: some View {
		Text(.currentDate, format: Self.style(date, presentation: presentation, unitsStyle: unitsStyle, capitalization: capitalization))
	}

	/// The live style for `Text(.currentDate, format:)`: formats "now" against `date`, for use inside an interpolation.
	static func style(_ date: Date, presentation: Date.AnchoredRelativeFormatStyle.Presentation = .named, unitsStyle: Date.AnchoredRelativeFormatStyle.UnitsStyle = .wide, capitalization: FormatStyleCapitalizationContext = .unknown) -> Date.AnchoredRelativeFormatStyle {
		Date.AnchoredRelativeFormatStyle(anchor: date, presentation: presentation, unitsStyle: unitsStyle, capitalizationContext: capitalization)
	}
}
