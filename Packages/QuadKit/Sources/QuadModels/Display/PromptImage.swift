import Foundation

/// The images of a prompt that has no text. `data` is the first image's bytes when they're inline and small
/// enough to keep for a thumbnail (base64 `source`, under `maxInlineBytes`).
public struct PromptImage: Sendable, Hashable {
	public let count: Int
	public let data: Data?

	public static let maxInlineBytes = InlineImage.maxBytes

	public init(count: Int, data: Data? = nil) {
		self.count = count
		self.data = data
	}

	/// For a user message made only of images (no text blocks), else nil.
	init?(_ content: [ContentBlock]) {
		let images = content.compactMap { if case .image(let raw) = $0 { raw } else { nil } }
		let hasText = content.contains { if case .text = $0 { true } else { false } }
		guard !images.isEmpty, !hasText else { return nil }
		self.init(count: images.count, data: InlineImage(block: images[0])?.data)
	}
}
