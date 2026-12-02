import Testing
@testable import QuadUI

struct MarkdownParserTests {
	@Test func blocksOfATypicalReply() {
		let text = """
		It's fixed.

		**Comparing the two:**

		- **Before:** 3 missing
		  across sessions
		- Now: none
		  1. nested
		2. back out

		## Heading
		| Signature | Note |
		|---|:--:|
		| `a|b` (new) | Fixed in `7301` |
		| c |

		```swift
		let x = 1
		```
		> quoted
		---
		"""
		let blocks = MarkdownParser.blocks(text)
		#expect(blocks.count == 8)
		#expect(blocks[0] == .paragraph("It's fixed."))
		#expect(blocks[1] == .paragraph("**Comparing the two:**"))
		guard case .list(let items) = blocks[2] else { Issue.record("not a list"); return }
		#expect(items.map(\.depth) == [0, 0, 1, 0])
		#expect(items.map(\.marker) == ["•", "•", "1.", "2."])
		#expect(items[0].text == "**Before:** 3 missing\nacross sessions")
		#expect(blocks[3] == .heading(level: 2, text: "Heading"))
		#expect(blocks[4] == .table(MarkdownTable(header: ["Signature", "Note"], rows: [["`a|b` (new)", "Fixed in `7301`"], ["c"]])))
		#expect(blocks[5] == .code(language: "swift", text: "let x = 1"))
		#expect(blocks[6] == .quote("quoted"))
		#expect(blocks[7] == .rule)
	}

	@Test func plainTextIsOneParagraphPerBlankLineSeparatedRun() {
		#expect(MarkdownParser.blocks("a\nb\n\nc") == [.paragraph("a\nb"), .paragraph("c")])
		#expect(MarkdownParser.blocks("a - b | c") == [.paragraph("a - b | c")])
		#expect(MarkdownParser.blocks("**bold** start") == [.paragraph("**bold** start")])
		#expect(MarkdownParser.blocks("") == [])
	}

	@Test func anUnclosedFenceRunsToTheEnd() {
		#expect(MarkdownParser.blocks("```\ncode\nmore") == [.code(language: nil, text: "code\nmore")])
	}

	@Test func inlineCodeAndLinksAreStyled() {
		let string = MarkdownInline.attributed("Use `x` or [docs](https://example.com)")
		#expect(string.runs.contains { $0.backgroundColor != nil && String(string[$0.range].characters) == "x" })
		#expect(string.runs.contains { $0.link != nil && $0.underlineStyle != nil })
	}
}
