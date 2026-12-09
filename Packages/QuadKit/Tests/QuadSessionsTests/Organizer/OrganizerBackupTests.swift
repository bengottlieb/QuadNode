import Foundation
import Testing
@testable import QuadSessions

/// organizer.json is backed up before a file from an older format is rewritten, never on ordinary saves.
@MainActor struct OrganizerBackupTests {
	let directory = FileManager.default.temporaryDirectory.appending(path: "OrganizerBackupTests-\(UUID().uuidString)/QuadNode")
	var fileURL: URL { directory.appending(path: SessionMetadataStore.fileName) }
	var backupFolder: URL { directory.appending(path: SessionMetadataStore.backupFolder) }

	func writeFile(_ json: String) throws {
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		try Data(json.utf8).write(to: fileURL)
	}

	func backups() -> [String] {
		(try? SessionMetadataStore.backups(in: backupFolder)) ?? []
	}

	@Test func ordinarySavesMakeNoBackup() throws {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		let store = SessionMetadataStore(directory: directory)
		store.togglePin("a")
		store.togglePin("b")
		#expect(SessionMetadataStore(directory: directory).metadata(for: "a").isPinned)
		#expect(backups().isEmpty)
	}

	@Test func aFileWithoutAVersionIsVersionOneAndNotBackedUp() throws {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		try writeFile(#"{"sessions":{"a":{"tags":["x"]}}}"#)
		let store = SessionMetadataStore(directory: directory)
		#expect(store.metadata(for: "a") == SessionMetadata(tags: ["x"]))
		store.togglePin("a")
		#expect(backups().isEmpty)
	}

	@Test func anOlderFormatIsBackedUpOnceBeforeItsFirstRewrite() throws {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		let original = #"{"version":0,"sessions":{"a":{"tags":["x"]}}}"#
		try writeFile(original)
		let store = SessionMetadataStore(directory: directory)
		#expect(backups().isEmpty)
		store.togglePin("a")
		let made = backups()
		#expect(made.count == 1)
		#expect(made.first?.hasPrefix("organizer-0-") == true)
		#expect(try String(contentsOf: backupFolder.appending(path: made[0]), encoding: .utf8) == original)
		store.togglePin("b")
		#expect(backups() == made)
		let json = try JSONSerialization.jsonObject(with: Data(contentsOf: fileURL)) as? [String: Any]
		#expect(json?["version"] as? Int == 1)
	}

	@Test func keepsTheNewestFiveBackups() throws {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		try writeFile(#"{"version":0,"sessions":{}}"#)
		let start = Date(timeIntervalSince1970: 1_700_000_000)
		for day in 0..<7 {
			try SessionMetadataStore.backUp(fileURL, version: day % 2, now: start.addingTimeInterval(Double(day) * 86_400))
		}
		let kept = backups()
		#expect(kept.count == 5)
		let newest = SessionMetadataStore.backupStamp(start.addingTimeInterval(6 * 86_400))
		#expect(kept.first == "organizer-0-\(newest).json")
		let oldest = SessionMetadataStore.backupStamp(start)
		#expect(!kept.contains { $0.contains(oldest) })
	}

	@Test func stampHasNoColons() {
		let stamp = SessionMetadataStore.backupStamp(Date(timeIntervalSince1970: 0))
		#expect(stamp == "1970-01-01T000000Z")
	}
}
