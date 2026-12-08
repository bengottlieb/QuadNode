import CryptoKit
import Foundation

/// A throwaway folder for the move file tests, removed by `remove()`.
struct MoveTestFolder {
	let root = FileManager.default.temporaryDirectory.appending(path: "MoveTests-\(UUID().uuidString)", directoryHint: .isDirectory)

	init() throws {
		try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
	}

	func file(_ name: String, _ text: String) throws -> URL {
		let url = root.appending(path: name)
		try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
		try Data(text.utf8).write(to: url)
		return url
	}

	func text(_ url: URL) -> String? {
		(try? Data(contentsOf: url)).map { String(decoding: $0, as: UTF8.self) }
	}

	func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

	func remove() { try? FileManager.default.removeItem(at: root) }

	static func sha(_ text: String) -> String {
		SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
	}
}
