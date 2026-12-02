import Foundation
import Testing
@testable import QuadModels

struct ToolResultImageTests {
	@Test func inlineImagesInAToolResultAreKeptForThumbnails() throws {
		let png = Data([0x89, 0x50, 0x4E, 0x47]).base64EncodedString()
		let json = """
		{"type":"tool_result","tool_use_id":"t1","is_error":false,"content":[{"type":"text","text":"Captured"},{"type":"image","source":{"type":"base64","media_type":"image/png","data":"\(png)"}},{"type":"image","source":{"type":"url","url":"https://example.com/a.png"}}]}
		"""
		let block = try JSONDecoder().decode(ContentBlock.self, from: Data(json.utf8))
		guard case .toolResult(let result) = block else { Issue.record("not a tool result"); return }
		#expect(result.text == "Captured")
		#expect(result.images.map(\.data) == [Data([0x89, 0x50, 0x4E, 0x47])], "URL images aren't inline")
		let message = APIMessage(role: "user", content: [block])
		let item = try #require(TranscriptItem.items(from: message, idPrefix: "e").first)
		guard case .toolResult(let display) = item.kind else { Issue.record("not a tool result item"); return }
		#expect(display.images.count == 1)
	}
}
