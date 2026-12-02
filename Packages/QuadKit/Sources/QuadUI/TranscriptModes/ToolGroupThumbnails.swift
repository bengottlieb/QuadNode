import SwiftUI
import QuadModels

/// Small rounded previews of a tool group's images (the first three), with "+N" for the rest.
struct ToolGroupThumbnails: View {
	let images: [InlineImage]
	static let shown = 3

	var body: some View {
		if !images.isEmpty {
			HStack {
				if images.count > Self.shown { Text("+\(images.count - Self.shown)") }
				ForEach(Array(images.prefix(Self.shown).enumerated()), id: \.offset) { _, image in
					ResultThumbnail(image: image)
				}
			}
		}
	}
}

/// One image a tool returned, a line or so tall.
struct ResultThumbnail: View {
	let image: InlineImage
	@State private var thumbnail: CGImage?
	@ScaledMetric private var height = 22
	@ScaledMetric private var cornerRadius = 4

	var body: some View {
		Group {
			if let thumbnail {
				Image(decorative: thumbnail, scale: 1)
					.resizable()
					.scaledToFill()
			} else {
				Rectangle().fill(.fill.tertiary)
			}
		}
		.frame(width: height * 1.6, height: height)
		.clipShape(.rect(cornerRadius: cornerRadius))
		.overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(.separator))
		.task(id: image) { thumbnail = ImagePromptBubble.thumbnail(image.data, maxPixels: 160) }
		.accessibilityHidden(true)
	}
}
