import SwiftUI

/// Inline Markdown (bold, italic, code, links, strikethrough) as an `AttributedString`, whitespace kept.
/// Code spans get a tinted background and links an underline, like the desktop app's messages.
enum MarkdownInline {
	/// Cached by text (`MarkdownCache`): parsing is the costly part of drawing a message row.
	static func attributed(_ text: String) -> AttributedString {
		cache.value(for: text, make: parse)
	}

	private static let cache = MarkdownCache<AttributedString>(countLimit: 4_000)

	private static func parse(_ text: String) -> AttributedString {
		let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
		var string = (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
		for run in string.runs {
			if run.inlinePresentationIntent?.contains(.code) == true {
				string[run.range].backgroundColor = Color.primary.opacity(0.07)
			}
			if run.link != nil {
				string[run.range].underlineStyle = .single
			}
		}
		return string
	}
}
