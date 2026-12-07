import Foundation
import Testing
@testable import QuadModels

/// Images in prompts and tool results: every one is kept in order, nil for one that can't be shown.
struct TranscriptImageTests {
	static let png = Data([0x89, 0x50, 0x4E, 0x47])

	static func block(_ data: Data = png) -> String {
		#"{"type":"image","source":{"type":"base64","media_type":"image/png","data":"\#(data.base64EncodedString())"}}"#
	}

	static let urlBlock = #"{"type":"image","source":{"type":"url","url":"https://example.com/a.png"}}"#

	static func items(_ blocks: [String]) throws -> [TranscriptItem.Kind] {
		let content = try blocks.map { try JSONDecoder().decode(ContentBlock.self, from: Data($0.utf8)) }
		return TranscriptItem.items(from: APIMessage(role: "user", content: content), idPrefix: "e").map(\.kind)
	}

	@Test func toolResultKeepsEveryImageInOrder() throws {
		let json = #"{"type":"tool_result","tool_use_id":"t1","is_error":false,"content":[{"type":"text","text":"Captured"},\#(Self.block()),\#(Self.urlBlock)]}"#
		let kinds = try Self.items([json])
		guard case .toolResult(let display) = kinds.first else { Issue.record("not a tool result item"); return }
		#expect(display.text == "Captured")
		#expect(display.images.map { $0?.data } == [Self.png, nil], "a URL image is a placeholder")
	}

	@Test func promptWithTextAndImagesIsOneItem() throws {
		let kinds = try Self.items([Self.block(), Self.block(Data([1, 2])), #"{"type":"text","text":"Look at these"}"#])
		#expect(kinds == [.userImage(PromptImage(images: [InlineImage(data: Self.png), InlineImage(data: Data([1, 2]))], text: "Look at these"))])
	}

	@Test func promptOfSeveralImagesKeepsThemAll() throws {
		let kinds = try Self.items([Self.block(), Self.urlBlock, Self.block(Data([3]))])
		#expect(kinds == [.userImage(PromptImage(images: [InlineImage(data: Self.png), nil, InlineImage(data: Data([3]))]))])
	}

	@Test func imagesBesideTextThatIsntAPromptAreLeftOut() throws {
		let kinds = try Self.items([Self.block(), #"{"type":"text","text":"<system-reminder>x</system-reminder>"}"#])
		#expect(!kinds.contains { if case .userImage = $0 { true } else { false } })
	}

	@Test func oversizeAndNonBase64ImagesArePlaceholders() throws {
		let big = String(repeating: "A", count: (InlineImage.maxBytes / 3 + 1) * 4)
		let oversize = try JSONDecoder().decode(JSONValue.self, from: Data(#"{"type":"image","source":{"type":"base64","data":"\#(big)"}}"#.utf8))
		#expect(InlineImage(block: oversize) == nil)
		#expect(InlineImage(block: try JSONDecoder().decode(JSONValue.self, from: Data(Self.urlBlock.utf8))) == nil)
		let atCap = try JSONDecoder().decode(JSONValue.self, from: Data(Self.block(Data(count: 3_000_000)).utf8))
		#expect(InlineImage(block: atCap)?.data.count == 3_000_000, "the cap is above the old 2 MB")
	}

	@Test func imageCutShortForAnotherMacIsAPlaceholder() throws {
		let line = #"{"type":"user","uuid":"u1","message":{"role":"user","content":[\#(Self.block(Data(count: 60_000))),{"type":"text","text":"Here"}]}}"#
		let fitted = TranscriptLine.fitted(Data(line.utf8), budget: 20_000)
		guard case .user(let message) = try JSONLines.decode(TranscriptEntry.self, from: fitted) else { Issue.record("not a user entry"); return }
		let kinds = TranscriptItem.items(from: message.message, idPrefix: "u1")
		#expect(kinds.map(\.kind) == [.userImage(PromptImage(images: [nil], text: "Here"))])
	}

	@Test func imageOnlyMessagesAreTypedPromptsWithoutDecoding() throws {
		let content = try [Self.block()].map { try JSONDecoder().decode(ContentBlock.self, from: Data($0.utf8)) }
		#expect(PromptImage.isImagesOnly(content))
		#expect(!PromptImage.isImagesOnly(content + [.text("hi")]))
	}
}
