import Foundation

/// Splits a Bash command the way the CLI matches permission rules: each command of a list or pipeline
/// (`&&`, `||`, `;`, `|`, `|&`, `&`, newline) is checked on its own, with redirections left out, and the
/// text is compared verbatim (quotes included). Verified live on 2.1.332: rules `Bash(touch a.txt)` and
/// `Bash(touch b.txt)` allow `touch a.txt && touch b.txt`, but `Bash(<the whole compound>)` doesn't.
enum BashCommandSplit {
	static func subcommands(_ command: String) -> [String] {
		var scanner = Scanner(Array(command))
		var segments: [[Character]] = []
		var current: [Character] = []
		while scanner.current != nil {
			if scanner.isTopLevel, let length = scanner.separatorLength() {
				segments.append(current)
				current = []
				scanner.skip(length)
			} else {
				let start = scanner.position
				scanner.advance()
				current += scanner.characters[start..<scanner.position]
			}
		}
		segments.append(current)
		return segments.map(withoutRedirections).filter { !$0.isEmpty }
	}

	/// The segment's words minus redirections (`> file`, `2>&1`, `&>out`, `< in`), trimmed.
	static func withoutRedirections(_ segment: [Character]) -> String {
		let words = Scanner.words(in: segment)
		var removed = IndexSet()
		var index = 0
		while index < words.count {
			let word = String(segment[words[index]])
			if let operatorLength = redirectionPrefix(word) {
				removed.insert(integersIn: words[index])
				if operatorLength == word.count, index + 1 < words.count {
					index += 1
					removed.insert(integersIn: words[index])
				}
			}
			index += 1
		}
		let kept = segment.indices.filter { !removed.contains($0) }.map { segment[$0] }
		return String(kept).split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
	}

	/// Length of a leading redirection operator (with optional fd), or nil if `word` isn't one.
	static func redirectionPrefix(_ word: String) -> Int? {
		guard let match = word.prefixMatch(of: /(?:[0-9]+|&)?(?:>>|>\||>&|>|<&|<>|<)/) else { return nil }
		return word.distance(from: word.startIndex, to: match.range.upperBound)
	}
}
