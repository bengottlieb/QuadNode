import CryptoKit
import Foundation
import QuadModels
@testable import QuadLink

/// Stands in for the app's receiver side (`NodeLink.moveReceiver`): `existing` is its own copy, sinks are files in
/// `folder`, and installing keeps the bytes in `installed`.
@MainActor final class FakeMoveReceiver: SessionMoveReceiver {
	let folder: URL
	var existing: Data?
	private(set) var installed: Data?
	private(set) var installs = 0
	private(set) var resumes = 0
	private(set) var leftoversRemoved = 0

	init(folder: URL, existing: Data? = nil) {
		self.folder = folder
		self.existing = existing
	}

	func existingCopy(of sessionID: String) async -> SessionMoveCopy? {
		existing.map { SessionMoveCopy(size: UInt64($0.count), sha256: sha256Hex($0)) }
	}

	func openSink(for move: IncomingMove, existing copy: SessionMoveCopy?) async throws -> any SessionMoveSink {
		try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
		let url = folder.appending(path: "\(move.moveID).part")
		try (copy == nil ? Data() : existing ?? Data()).write(to: url)
		return FileSink(url: url)
	}

	func install(_ move: IncomingMove, from sink: any SessionMoveSink) async throws {
		installs += 1
		installed = try Data(contentsOf: (sink as! FileSink).url)
	}

	func resume(_ move: IncomingMove) async { resumes += 1 }
	func removeLeftoverParts() async { leftoversRemoved += 1 }
}

final class FileSink: SessionMoveSink {
	let url: URL

	init(url: URL) {
		self.url = url
	}

	func append(_ bytes: Data) async throws {
		let handle = try FileHandle(forWritingTo: url)
		defer { try? handle.close() }
		try handle.seekToEnd()
		try handle.write(contentsOf: bytes)
	}

	func finish() async throws -> String { sha256Hex(try Data(contentsOf: url)) }
	func discard() async { try? FileManager.default.removeItem(at: url) }
}

func sha256Hex(_ data: Data) -> String {
	SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}
