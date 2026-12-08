import Foundation
import Observation
import QuadModels
@testable import QuadLink

/// Stands in for the app's owner side of a move of `s1` (`NodeLink.moveOwner`), over a temp transcript: records every
/// mark written and cleared, hosted sessions stopped and sessions unpublished. With `growsAfterSnapshot`, a line is
/// appended right after the snapshot is taken.
@MainActor @Observable final class FakeMoveOwner: SessionMoveOwner {
	let transcript: URL
	var availability: SessionTakeOver? = .available
	var growsAfterSnapshot = false
	private(set) var marks: [SessionMoveMark] = []
	private(set) var mark: SessionMoveMark?
	private(set) var stops: [String] = []
	private(set) var unpublished: [String] = []

	init(transcript: URL) {
		self.transcript = transcript
	}

	func moveAvailability(of sessionID: String) -> SessionTakeOver? { sessionID == "s1" ? availability : nil }

	func moveOffer(for sessionID: String, existingSize: UInt64?) async -> SessionMoveOffer? {
		guard sessionID == "s1", let data = try? Data(contentsOf: transcript) else { return nil }
		let prefix = existingSize.flatMap { $0 <= data.count ? sha256Hex(data.prefix(Int($0))) : nil }
		return SessionMoveOffer(availability: availability ?? .blocked(reason: ""), size: UInt64(data.count), gitBranch: "main", uncommittedChanges: .clean, prefixSHA256: prefix)
	}

	func openMoveSnapshot(of sessionID: String) async throws -> any SessionMoveSnapshot {
		let snapshot = try FileSnapshot(url: transcript)
		if growsAfterSnapshot {
			let handle = try FileHandle(forWritingTo: transcript)
			try handle.seekToEnd()
			try handle.write(contentsOf: Data(#"{"late":true}"#.utf8 + [10]))
			try handle.close()
		}
		return snapshot
	}

	func writeMovedMark(_ mark: SessionMoveMark, for sessionID: String) async throws {
		marks.append(mark)
		self.mark = mark
	}

	func clearMovedMark(for sessionID: String, moveID: UUID) async {
		if mark?.moveID == moveID { mark = nil }
	}

	func stopHostedSession(_ sessionID: String) async { stops.append(sessionID) }
	func unpublishMovedSession(_ sessionID: String) { unpublished.append(sessionID) }

	func marks(_ state: SessionMoveMark.State) -> Int { marks.filter { $0.state == state }.count }
}

/// The transcript's bytes when it was opened.
struct FileSnapshot: SessionMoveSnapshot {
	let url: URL
	let data: Data
	var size: UInt64 { UInt64(data.count) }
	var sha256: String { sha256Hex(data) }

	init(url: URL) throws {
		self.url = url
		data = try Data(contentsOf: url)
	}

	func read(at offset: UInt64, count: Int) async throws -> Data { data.subdata(in: Int(offset)..<Int(offset) + count) }
	func sha256(ofFirst count: UInt64) async throws -> String? { count <= size ? sha256Hex(data.prefix(Int(count))) : nil }
	func hasGrown() async -> Bool { (try? Data(contentsOf: url).count) != data.count }
}
