import Foundation

/// Tolerant helpers for the XML-ish tags the CLI wraps injected user content in (`<task-notification>`,
/// `<command-name>`, `<pasted_content id="…">`, …). Not an XML parser: missing closing tags are tolerated.
enum TaggedText {
	/// The name of the tag `text` starts with (lowercase letters, `-`, `_`), else nil.
	static func leadingTag(_ text: String) -> String? {
		guard text.first == "<" else { return nil }
		let name = text.dropFirst().prefix { ($0.isASCII && $0.isLowercase) || $0 == "-" || $0 == "_" }
		let next = text.dropFirst(name.count + 1).first
		guard !name.isEmpty, next == ">" || next?.isWhitespace == true else { return nil }
		return String(name)
	}

	/// The trimmed text between `<name …>` and `</name…>` (or the end, when unclosed).
	static func inner(_ name: String, in text: String) -> String? {
		guard let open = openRange(name, in: text) else { return nil }
		let body = text[open.upperBound...]
		let end = body.range(of: "</\(name)")?.lowerBound ?? body.endIndex
		return body[..<end].trimmingCharacters(in: .whitespacesAndNewlines)
	}

	/// Leading `<name>…</name>` blocks' contents, and what follows them (trimmed).
	static func strippingLeading(_ name: String, from text: String) -> (blocks: [String], rest: String) {
		var blocks: [String] = []
		var rest = Substring(text)
		while leadingTag(String(rest)) == name, let close = rest.range(of: "</\(name)>") {
			blocks.append(inner(name, in: String(rest[..<close.upperBound])) ?? "")
			rest = rest[close.upperBound...].drop { $0.isWhitespace }
		}
		return (blocks, String(rest).trimmingCharacters(in: .whitespacesAndNewlines))
	}

	/// `text` with every `<name …>` and `</name …>` tag removed, keeping their contents.
	static func unwrapping(_ name: String, in text: String) -> String {
		var result = text
		for marker in ["</\(name)", "<\(name)"] {
			while let start = result.range(of: marker), let end = result[start.upperBound...].firstIndex(of: ">") {
				result.removeSubrange(start.lowerBound...end)
			}
		}
		return result.trimmingCharacters(in: .whitespacesAndNewlines)
	}

	/// `text` ends with the closing tag of `name` (`</name>` or `</name …>`).
	static func isWhollyWrapped(_ text: String, in name: String) -> Bool {
		guard text.hasSuffix(">"), let close = text.range(of: "</\(name)", options: .backwards) else { return false }
		let next = text[close.upperBound...].first
		return next == ">" || next?.isWhitespace == true
	}

	/// The value of `name="…"` in the leading tag.
	static func attribute(_ name: String, in text: String) -> String? {
		guard let tagEnd = text.firstIndex(of: ">") else { return nil }
		let tag = text[..<tagEnd]
		guard let start = tag.range(of: " \(name)=\"") else { return nil }
		let value = tag[start.upperBound...].prefix { $0 != "\"" }
		return value.isEmpty ? nil : String(value)
	}

	private static func openRange(_ name: String, in text: String) -> Range<String.Index>? {
		var searchStart = text.startIndex
		while let range = text.range(of: "<\(name)", range: searchStart..<text.endIndex) {
			let next = text[range.upperBound...].first
			if next == ">" || next?.isWhitespace == true, let close = text[range.upperBound...].firstIndex(of: ">") {
				return range.lowerBound..<text.index(after: close)
			}
			searchStart = range.upperBound
		}
		return nil
	}
}
