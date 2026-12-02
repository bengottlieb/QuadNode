import SwiftUI

extension EnvironmentValues {
	/// Compact and Messages modes: the desktop app's reading layout. One centred column of readable width on the
	/// plain background, ~15pt text, generous spacing, notices in bordered boxes and replies with a footer.
	@Entry var transcriptReadingStyle = false
}

/// Text sizes for the reading style, scaled from 15pt with Dynamic Type (relative to `.body`). Outside the reading
/// style each falls back to the system text style it replaces.
enum ReadingFont {
	/// Prose, bubbles, lists and tables.
	case body
	/// Tool-summary lines and notices: one step smaller.
	case secondary
	/// Code blocks.
	case code
	/// Level-1 headings.
	case title

	/// The reading size of `.body`; the column is about 80 characters of it (`readableWidth`).
	static let baseSize: CGFloat = 15
	/// Column width in multiples of the text size: about 80 characters of the system font.
	static let columnEms: CGFloat = 49

	func font(isReadingStyle: Bool, body size: CGFloat) -> Font {
		switch (self, isReadingStyle) {
		case (.body, true): .system(size: size)
		case (.secondary, true): .system(size: size * 14 / 15)
		case (.code, true): .system(size: size * 13 / 15, design: .monospaced)
		case (.title, true): .system(size: size * 18 / 15, weight: .bold)
		case (.body, false): .body
		case (.secondary, false): .body
		case (.code, false): .callout.monospaced()
		case (.title, false): .title3.bold()
		}
	}
}

extension View {
	func readingFont(_ font: ReadingFont) -> some View {
		modifier(ReadingFontModifier(font: font))
	}
}

private struct ReadingFontModifier: ViewModifier {
	let font: ReadingFont
	@Environment(\.transcriptReadingStyle) private var isReadingStyle
	@ScaledMetric(relativeTo: .body) private var size = ReadingFont.baseSize

	func body(content: Content) -> some View {
		content.font(font.font(isReadingStyle: isReadingStyle, body: size))
	}
}
