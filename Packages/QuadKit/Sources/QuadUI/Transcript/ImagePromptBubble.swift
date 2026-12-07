import SwiftUI
import QuadModels

/// A prompt with images: the images (each opening full size), then the prompt's text in the user's bubble,
/// or "Image"/"N images" when it has no text.
struct ImagePromptBubble: View {
	let image: PromptImage
	@ScaledMetric private var gutter = 48

	var body: some View {
		HStack {
			Spacer(minLength: gutter)
			VStack(alignment: .trailing) {
				ImageStrip(images: image.images, anchor: .trailing)
				UserBubble {
					if let text = image.text {
						Text(MessageBubble.markdown(text))
							.textSelection(.enabled)
					} else {
						Label(image.count == 1 ? "Image" : "\(image.count) images", systemImage: "photo")
					}
				}
			}
		}
	}
}
