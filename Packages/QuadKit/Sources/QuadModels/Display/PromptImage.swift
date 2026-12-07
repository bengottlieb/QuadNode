import Foundation

/// The images of a prompt, with the prompt's text when it has some.
public struct PromptImage: Sendable, Hashable {
	/// Every image in order; nil for one that can't be shown (not inline, over `InlineImage.maxBytes`, or invalid).
	public let images: [InlineImage?]
	/// The prompt's text; nil for a prompt made only of images.
	public let text: String?

	public var count: Int { images.count }

	public init(images: [InlineImage?], text: String? = nil) {
		self.images = images
		self.text = text
	}

	/// From the message's `image` content blocks.
	init(blocks: [JSONValue], text: String? = nil) {
		self.init(images: blocks.map { InlineImage(block: $0) }, text: text)
	}

	/// A user message made only of images (no text blocks). Doesn't decode them.
	static func isImagesOnly(_ content: [ContentBlock]) -> Bool {
		let hasImage = content.contains { if case .image = $0 { true } else { false } }
		let hasText = content.contains { if case .text = $0 { true } else { false } }
		return hasImage && !hasText
	}
}
