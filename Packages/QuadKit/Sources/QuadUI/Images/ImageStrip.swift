import SwiftUI
import QuickLook
import QuadModels

/// A message's images side by side (scrolling sideways when they don't fit); clicking one opens Quick Look on it,
/// paging through the message's other images.
struct ImageStrip: View {
	let images: [InlineImage?]
	/// Where the images sit when they don't fill the width: `.leading`, or `.trailing` under a user bubble.
	var anchor: UnitPoint = .leading
	@State private var preview: URL?
	@State private var files: [URL] = []

	var body: some View {
		ViewThatFits(in: .horizontal) {
			ImageStripRow(images: images, open: open)
			ScrollView(.horizontal) {
				ImageStripRow(images: images, open: open)
			}
			.defaultScrollAnchor(anchor)
		}
		.quickLookPreview($preview, in: files)
	}

	private func open(_ index: Int) {
		Task {
			let urls = await ImagePreviewFiles.urls(for: images)
			files = urls.compactMap(\.self)
			preview = urls[index]
		}
	}
}

/// The thumbnails in a row.
struct ImageStripRow: View {
	let images: [InlineImage?]
	let open: (Int) -> Void

	var body: some View {
		HStack {
			ForEach(images.indices, id: \.self) { index in
				ImageThumbnail(image: images[index]) { open(index) }
			}
		}
	}
}
