import Foundation
import CryptoKit
import ImageIO
import UniformTypeIdentifiers
import QuadModels

/// Image bytes as files for Quick Look: `<temporary directory>/TranscriptImages/<SHA-256 of the bytes>.<extension>`,
/// the extension from the image data's type. Written on first open and reused while they exist; the system clears
/// the temporary directory.
enum ImagePreviewFiles {
	static let folder = FileManager.default.temporaryDirectory.appending(path: "TranscriptImages", directoryHint: .isDirectory)

	/// A file for each image, in order; nil for one that isn't inline, isn't an image ImageIO knows, or couldn't be written.
	@concurrent static func urls(for images: [InlineImage?]) async -> [URL?] {
		images.map { image in image.flatMap(file) }
	}

	static func file(for image: InlineImage) -> URL? {
		guard let source = CGImageSourceCreateWithData(image.data as CFData, nil), let type = CGImageSourceGetType(source), let ext = UTType(type as String)?.preferredFilenameExtension else { return nil }
		let name = SHA256.hash(data: image.data).map { String(format: "%02x", $0) }.joined()
		let url = folder.appending(path: "\(name).\(ext)")
		if FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) { return url }
		do {
			try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
			try image.data.write(to: url, options: .atomic)
			return url
		} catch {
			return nil
		}
	}
}
