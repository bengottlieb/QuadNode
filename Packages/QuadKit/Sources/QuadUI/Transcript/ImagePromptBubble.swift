import SwiftUI
import ImageIO
import QuadModels

/// A prompt made only of images: a thumbnail of the first when its bytes are inline, else a placeholder.
struct ImagePromptBubble: View {
	let image: PromptImage
	@State private var thumbnail: CGImage?
	@ScaledMetric private var gutter = 48
	@ScaledMetric private var maxHeight = 160
	@ScaledMetric private var cornerRadius = 12

	var body: some View {
		HStack {
			Spacer(minLength: gutter)
			VStack(alignment: .trailing) {
				if let thumbnail {
					Image(decorative: thumbnail, scale: 1)
						.resizable()
						.scaledToFit()
						.frame(maxHeight: maxHeight)
						.clipShape(.rect(cornerRadius: cornerRadius))
				}
				UserBubble {
					Label(image.count == 1 ? "Image" : "\(image.count) images", systemImage: "photo")
				}
			}
		}
		.task(id: image) { thumbnail = Self.thumbnail(image.data) }
	}

	static func thumbnail(_ data: Data?, maxPixels: Int = 480) -> CGImage? {
		guard let data, let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
		let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: maxPixels, kCGImageSourceCreateThumbnailWithTransform: true] as CFDictionary
		return CGImageSourceCreateThumbnailAtIndex(source, 0, options)
	}
}
