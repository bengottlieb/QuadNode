import Foundation

/// A block of an agent message's Markdown. Inline syntax (bold, code, links) stays in the strings and is
/// rendered by `MarkdownInline`.
enum MarkdownBlock: Sendable, Hashable {
	case paragraph(String)
	case heading(level: Int, text: String)
	case list([MarkdownListItem])
	case code(language: String?, text: String)
	case table(MarkdownTable)
	case quote(String)
	case rule
}

/// One list item: `marker` is "•" or "3." ; `depth` is its nesting level (0 for top level).
struct MarkdownListItem: Sendable, Hashable {
	let depth: Int
	let marker: String
	var text: String
}

struct MarkdownTable: Sendable, Hashable {
	let header: [String]
	let rows: [[String]]

	var columnCount: Int { max(header.count, rows.map(\.count).max() ?? 0) }

	/// "| a | `b|c` |" → ["a", "`b|c`"]: pipes inside code spans or escaped as `\|` don't split cells.
	static func cells(_ line: String) -> [String] {
		var trimmed = line.trimmingCharacters(in: .whitespaces)
		if trimmed.hasPrefix("|") { trimmed.removeFirst() }
		if trimmed.hasSuffix("|"), !trimmed.hasSuffix("\\|") { trimmed.removeLast() }
		var cells: [String] = []
		var current = ""
		var inCode = false
		var previous: Character?
		for character in trimmed {
			if character == "`" { inCode.toggle() }
			if character == "|", !inCode, previous != "\\" {
				cells.append(current)
				current = ""
			} else {
				current.append(character)
			}
			previous = character
		}
		cells.append(current)
		return cells.map { $0.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "\\|", with: "|") }
	}

	/// "|---|:--:|" style separator under a header row.
	static func isSeparator(_ line: String) -> Bool {
		let cells = cells(line)
		return !cells.isEmpty && cells.allSatisfy { cell in
			cell.contains("-") && cell.allSatisfy { "-:".contains($0) }
		}
	}
}
