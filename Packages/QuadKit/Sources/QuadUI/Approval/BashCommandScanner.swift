import Foundation

extension BashCommandSplit {
	/// Walks a command tracking quotes, escapes, backticks and `( )` nesting, so separators and word
	/// breaks inside them are ignored.
	struct Scanner {
		let characters: [Character]
		private(set) var position = 0
		private var quote: Character?
		private var depth = 0

		init(_ characters: [Character]) {
			self.characters = characters
		}

		var current: Character? { position < characters.count ? characters[position] : nil }
		var isTopLevel: Bool { quote == nil && depth == 0 }

		mutating func advance() {
			guard let character = current else { return }
			if character == "\\", quote != "'" {
				position += min(2, characters.count - position)
				return
			}
			switch (quote, character) {
			case (nil, "'"), (nil, "\""), (nil, "`"): quote = character
			case (nil, "("): depth += 1
			case (nil, ")"): depth = max(0, depth - 1)
			case (let open?, _) where open == character: quote = nil
			default: break
			}
			position += 1
		}

		mutating func skip(_ count: Int) {
			position += count
		}

		/// At top level: the length of a list/pipeline operator starting here, else nil.
		/// `&` next to `<`/`>` belongs to a redirection (`2>&1`, `&>file`), not a separator.
		func separatorLength() -> Int? {
			guard let character = current else { return nil }
			let next = position + 1 < characters.count ? characters[position + 1] : nil
			let previous = position > 0 ? characters[position - 1] : nil
			switch character {
			case "&" where next == "&", "|" where next == "|", "|" where next == "&": return 2
			case "|", ";", "\n": return 1
			case "&" where next != ">" && previous != ">" && previous != "<": return 1
			default: return nil
			}
		}

		/// Ranges of whitespace-separated words, respecting quotes and nesting.
		static func words(in characters: [Character]) -> [Range<Int>] {
			var scanner = Scanner(characters)
			var words: [Range<Int>] = []
			var start: Int?
			while let character = scanner.current {
				if scanner.isTopLevel, character.isWhitespace {
					if let begin = start { words.append(begin..<scanner.position) }
					start = nil
					scanner.advance()
				} else {
					if start == nil { start = scanner.position }
					scanner.advance()
				}
			}
			if let begin = start { words.append(begin..<characters.count) }
			return words
		}
	}
}
