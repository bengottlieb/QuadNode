import Foundation

/// Splits Markdown into blocks: paragraphs, ATX headings, bullet and numbered lists (nested by indent),
/// fenced code, pipe tables, block quotes and rules. Anything else is paragraph text. Never fails.
enum MarkdownParser {
	static func blocks(_ text: String) -> [MarkdownBlock] {
		var lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")[...]
		var blocks: [MarkdownBlock] = []
		var paragraph: [String] = []
		func closeParagraph() {
			if !paragraph.isEmpty { blocks.append(.paragraph(paragraph.joined(separator: "\n"))) }
			paragraph = []
		}
		while let line = lines.popFirst() {
			let trimmed = line.trimmingCharacters(in: .whitespaces)
			let block: MarkdownBlock? = if trimmed.isEmpty {
				nil
			} else if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
				code(opening: trimmed, &lines)
			} else if let heading = heading(trimmed) {
				heading
			} else if isRule(trimmed) {
				.rule
			} else if trimmed.hasPrefix(">") {
				quote(first: trimmed, &lines)
			} else if trimmed.contains("|"), let next = lines.first, MarkdownTable.isSeparator(next) {
				table(header: trimmed, &lines)
			} else if MarkdownListParser.item(line) != nil {
				.list(MarkdownListParser.items(first: line, &lines))
			} else {
				nil
			}
			if let block {
				closeParagraph()
				blocks.append(block)
			} else if trimmed.isEmpty {
				closeParagraph()
			} else {
				paragraph.append(trimmed)
			}
		}
		closeParagraph()
		return blocks
	}

	private static func code(opening: String, _ lines: inout ArraySlice<String>) -> MarkdownBlock {
		let fence = String(opening.prefix(3))
		let language = opening.dropFirst(3).trimmingCharacters(in: .whitespaces)
		var body: [String] = []
		while let line = lines.popFirst(), !line.trimmingCharacters(in: .whitespaces).hasPrefix(fence) {
			body.append(line)
		}
		return .code(language: language.isEmpty ? nil : language, text: body.joined(separator: "\n"))
	}

	private static func heading(_ line: String) -> MarkdownBlock? {
		let hashes = line.prefix { $0 == "#" }.count
		guard (1...6).contains(hashes), line.dropFirst(hashes).first == " " else { return nil }
		let text = line.dropFirst(hashes).trimmingCharacters(in: .whitespaces)
		return .heading(level: hashes, text: text.trimmingCharacters(in: CharacterSet(charactersIn: "# ")))
	}

	private static func isRule(_ line: String) -> Bool {
		let marks = line.filter { $0 != " " }
		guard marks.count >= 3, let first = marks.first, "-*_".contains(first) else { return false }
		return marks.allSatisfy { $0 == first }
	}

	private static func quote(first: String, _ lines: inout ArraySlice<String>) -> MarkdownBlock {
		var body = [first]
		while let next = lines.first?.trimmingCharacters(in: .whitespaces), next.hasPrefix(">") {
			body.append(next)
			lines.removeFirst()
		}
		return .quote(body.map { $0.dropFirst().trimmingCharacters(in: .whitespaces) }.joined(separator: "\n"))
	}

	private static func table(header: String, _ lines: inout ArraySlice<String>) -> MarkdownBlock {
		lines.removeFirst()
		var rows: [[String]] = []
		while let next = lines.first?.trimmingCharacters(in: .whitespaces), !next.isEmpty, next.contains("|") {
			rows.append(MarkdownTable.cells(next))
			lines.removeFirst()
		}
		return .table(MarkdownTable(header: MarkdownTable.cells(header), rows: rows))
	}
}
