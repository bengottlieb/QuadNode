import Foundation
import Testing
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import QuadModels
@testable import QuadUI

/// A prompt's images stay in its row and turn; thumbnails and preview files come from whole images only.
struct TranscriptImageRowTests {
	static func png() throws -> Data {
		let context = try #require(CGContext(data: nil, width: 8, height: 4, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
		let image = try #require(context.makeImage())
		let data = NSMutableData()
		let destination = try #require(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
		CGImageDestinationAddImage(destination, image, nil)
		#expect(CGImageDestinationFinalize(destination))
		return data as Data
	}

	@Test func promptWithImagesIsOneTurnAndOneMessage() throws {
		let prompt = PromptImage(images: [InlineImage(data: try Self.png()), nil], text: "What's wrong here?")
		let rows = TranscriptFold(history: [TranscriptItem(id: "u#0", kind: .userImage(prompt)), TranscriptItem(id: "a#0", kind: .assistantText("A gap."))]).items
		let turns = TranscriptTurn.turns(rows)
		#expect(turns.count == 1)
		#expect(turns.first?.prompt == "What's wrong here?")
		#expect(TranscriptDisplayItem.messages(rows).map(\.id) == ["u#0", "a#0"])
	}

	@Test func thumbnailsOnlyFromWholeImages() async throws {
		let png = try Self.png()
		let thumbnail = await InlineImage(data: png).thumbnail(maxPixels: 4)
		#expect(thumbnail?.width == 4)
		#expect(await InlineImage(data: png.prefix(png.count / 2)).thumbnail(maxPixels: 4) == nil, "cut short")
		#expect(await InlineImage(data: Data("not an image".utf8)).thumbnail(maxPixels: 4) == nil)
	}

	@Test func previewFilesAreNamedByHashWithTheImagesExtension() async throws {
		let png = try Self.png()
		let urls = await ImagePreviewFiles.urls(for: [InlineImage(data: png), nil, InlineImage(data: Data("text".utf8))])
		let url = try #require(urls[0])
		#expect(url.pathExtension == "png")
		#expect(url.deletingLastPathComponent().lastPathComponent == "TranscriptImages")
		#expect(try Data(contentsOf: url) == png)
		#expect(urls[1] == nil && urls[2] == nil)
		#expect(await ImagePreviewFiles.urls(for: [InlineImage(data: png)]) == [url], "same bytes, same file")
	}
}
