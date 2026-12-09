import Foundation

/// Before a file written in an older format is rewritten, a copy goes to `Backups/organizer-<version>-<date>.json`
/// beside it; the newest `backupLimit` copies are kept. Ordinary saves make no backup.
extension SessionMetadataStore {
	nonisolated static let backupLimit = 5
	nonisolated static let backupFolder = "Backups"

	/// True when the save may go ahead: the file is in the current format (or newer), or its backup was made.
	func backUpOlderFormat(_ fileURL: URL, now: Date = .now) -> Bool {
		guard let version = fileVersion, version < File.currentVersion else { return true }
		do {
			try Self.backUp(fileURL, version: version, now: now)
			fileVersion = nil
			return true
		} catch {
			lastError = "Couldn't back up \(fileURL.lastPathComponent): \(error.localizedDescription)"
			return false
		}
	}

	/// Copies the file into its `Backups` folder, then removes all but the newest `backupLimit` backups.
	nonisolated static func backUp(_ fileURL: URL, version: Int, now: Date) throws {
		let folder = fileURL.deletingLastPathComponent().appending(path: backupFolder, directoryHint: .isDirectory)
		try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
		let destination = folder.appending(path: "organizer-\(version)-\(backupStamp(now)).json")
		try? FileManager.default.removeItem(at: destination)
		try FileManager.default.copyItem(at: fileURL, to: destination)
		for old in try backups(in: folder).dropFirst(backupLimit) {
			try? FileManager.default.removeItem(at: folder.appending(path: old))
		}
	}

	/// Backup file names, newest first (by the date in the name, whatever the version).
	nonisolated static func backups(in folder: URL) throws -> [String] {
		try FileManager.default.contentsOfDirectory(atPath: folder.path)
			.filter { $0.hasPrefix("organizer-") && $0.hasSuffix(".json") }
			.sorted { backupDate($0) > backupDate($1) }
	}

	/// ISO 8601 in UTC without colons (Finder shows them as slashes): `2026-12-09T153012Z`.
	nonisolated static func backupStamp(_ date: Date) -> String {
		date.formatted(Date.ISO8601FormatStyle(timeSeparator: .omitted, timeZone: .gmt))
	}

	/// The date part of `organizer-<version>-<date>.json`, which sorts in time order.
	private nonisolated static func backupDate(_ name: String) -> Substring {
		let rest = name.dropFirst("organizer-".count).dropLast(".json".count)
		return rest.drop { $0 != "-" }.dropFirst()
	}
}
