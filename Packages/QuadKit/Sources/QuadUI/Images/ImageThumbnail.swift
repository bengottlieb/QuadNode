import SwiftUI
import QuadModels

/// One image at a readable size, a button that opens it; a small "Image" placeholder when it can't be shown
/// (not inline, too large, or not a whole image).
struct ImageThumbnail: View {
	let image: InlineImage?
	let open: () -> Void
	@State private var thumbnail: CGImage?
	@State private var isUnreadable = false
	@ScaledMetric private var height = 160
	@CornerRadius(.inner) private var cornerRadius

	var body: some View {
		Group {
			if let thumbnail {
				Button(action: open) {
					Image(decorative: thumbnail, scale: 1)
						.resizable()
						.aspectRatio(CGFloat(thumbnail.width) / CGFloat(max(thumbnail.height, 1)), contentMode: .fit)
						.frame(height: height)
						.clipShape(.rect(cornerRadius: cornerRadius))
						.overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(.separator))
				}
				.buttonStyle(.plain)
				.help("Open the image")
				.accessibilityLabel("Image")
			} else if image == nil || isUnreadable {
				ImagePlaceholder()
			} else {
				Color.clear
					.frame(width: height, height: height)
					.insetSurface()
			}
		}
		.task(id: image) {
			thumbnail = await image?.thumbnail(maxPixels: 640)
			isUnreadable = thumbnail == nil
		}
	}
}

/// Stands in for an image that can't be shown.
struct ImagePlaceholder: View {
	@ScaledMetric private var verticalInset = 8

	var body: some View {
		Label("Image", systemImage: "photo")
			.font(.callout)
			.foregroundStyle(.secondary)
			.padding(.horizontal)
			.padding(.vertical, verticalInset)
			.insetSurface()
	}
}
