import Foundation
import ImageIO
import QuadModels

extension InlineImage {
	/// The image downsampled to at most `maxPixels` on its longer side, off the main actor; nil when ImageIO can't
	/// read the whole image (not an image, or bytes cut short).
	@concurrent func thumbnail(maxPixels: Int) async -> CGImage? {
		guard let source = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete else { return nil }
		let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: maxPixels, kCGImageSourceCreateThumbnailWithTransform: true] as CFDictionary
		return CGImageSourceCreateThumbnailAtIndex(source, 0, options)
	}
}
