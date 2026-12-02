import Foundation

/// Bullet ("- ", "* ", "+ ") and numbered ("1. ", "1) ") list items. Nesting follows indentation; indented
/// lines without a marker continue the previous item; one blank line between items keeps the list going.
enum MarkdownListParser {
	/// The item's indent (in spaces), display marker and text, if `line` starts a list item.
	static func item(_ line: String) -> (indent: Int, marker: String, text: String)? {
		let indent = line.prefix { $0 == " " || $0 == "\t" }.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
		let rest = line.drop { $0 == " " || $0 == "\t" }
		if let first = rest.first, "-*+".contains(first), rest.dropFirst().first == " " {
			return (indent, "•", rest.dropFirst(2).trimmingCharacters(in: .whitespaces))
		}
		let digits = rest.prefix { $0.isNumber }
		let afterDigits = rest.dropFirst(digits.count)
		guard (1...9).contains(digits.count), let delimiter = afterDigits.first, ".)".contains(delimiter), afterDigits.dropFirst().first == " " else { return nil }
		return (indent, "\(digits).", afterDigits.dropFirst(2).trimmingCharacters(in: .whitespaces))
	}

	static func items(first: String, _ lines: inout ArraySlice<String>) -> [MarkdownListItem] {
		var items: [MarkdownListItem] = []
		var indents: [Int] = []
		func add(_ parsed: (indent: Int, marker: String, text: String)) {
			while let last = indents.last, parsed.indent < last { indents.removeLast() }
			if indents.last.map({ parsed.indent > $0 }) ?? true { indents.append(parsed.indent) }
			items.append(MarkdownListItem(depth: indents.count - 1, marker: parsed.marker, text: parsed.text))
		}
		if let parsed = item(first) { add(parsed) }
		while let next = lines.first {
			let trimmed = next.trimmingCharacters(in: .whitespaces)
			if let parsed = item(next) {
				add(parsed)
			} else if trimmed.isEmpty {
				guard let after = lines.dropFirst().first, item(after) != nil else { break }
			} else if next.first == " " || next.first == "\t", !items.isEmpty {
				items[items.count - 1].text += "\n" + trimmed
			} else {
				break
			}
			lines.removeFirst()
		}
		return items
	}
}
