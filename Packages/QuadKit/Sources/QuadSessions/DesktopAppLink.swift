import Foundation

/// Opening a session in the desktop app: its `claude://claude.ai/epitaxy/<local id>` link, with the `local_…` id from
/// the live registry record (`hostSessionId`) or, for a session nothing runs, from the desktop app's own session files
/// (docs/protocol.md, "Desktop app session ids").
public enum DesktopAppLink {
	/// `~/Library/Application Support/Claude/claude-code-sessions`: `<account>/<org>/local_<uuid>.json`, one per
	/// desktop session, each with its `sessionId` (the local id) and `cliSessionId`.
	public static var standardSessionsDirectory: URL {
		URL.applicationSupportDirectory.appending(path: "Claude/claude-code-sessions", directoryHint: .isDirectory)
	}

	/// The desktop app's id for `session`: the live owner's `hostSessionId`, else the id `index` maps it to.
	public static func hostSessionId(for session: SessionSummary, index: [String: Session]) -> String? {
		if let host = session.owner?.hostSessionId, isLocalId(host) { return host }
		return index[session.id].map(\.desktopId).flatMap { isLocalId($0) ? $0 : nil }
	}

	/// What the desktop app's session file says about one CLI session.
	public struct Session: Sendable, Hashable {
		/// The desktop app's `local_…` id.
		public var desktopId: String
		/// The user archived it in the desktop app (`isArchived`; a missing field counts as not archived).
		public var isArchived: Bool

		public init(desktopId: String, isArchived: Bool = false) {
			self.desktopId = desktopId
			self.isArchived = isArchived
		}
	}

	/// The link that brings `hostSessionId`'s session to the front in the desktop app; nil for anything but a
	/// plain `local_…` id.
	public static func url(hostSessionId: String) -> URL? {
		guard isLocalId(hostSessionId) else { return nil }
		return URL(string: "claude://claude.ai/epitaxy/\(hostSessionId)")
	}

	/// CLI session id → its desktop `local_…` id and archived flag, from the session files under `directory` (read only; unreadable or
	/// malformed files are skipped).
	public static func index(directory: URL = standardSessionsDirectory) -> [String: Session] {
		let manager = FileManager.default
		var index: [String: Session] = [:]
		for account in contents(of: directory, manager) {
			for org in contents(of: account, manager) {
				for file in contents(of: org, manager) where file.lastPathComponent.hasPrefix("local_") && file.pathExtension == "json" {
					guard let data = try? Data(contentsOf: file), let entry = try? JSONDecoder().decode(Entry.self, from: data), let cli = entry.cliSessionId, isLocalId(entry.sessionId) else { continue }
					index[cli] = Session(desktopId: entry.sessionId, isArchived: entry.isArchived ?? false)
				}
			}
		}
		return index
	}

	private struct Entry: Decodable {
		let sessionId: String
		let cliSessionId: String?
		let isArchived: Bool?
	}

	private static func contents(of directory: URL, _ manager: FileManager) -> [URL] {
		(try? manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
	}

	/// `local_` followed by letters, digits and dashes (a UUID), so it's safe in a URL path.
	static func isLocalId(_ id: String) -> Bool {
		id.hasPrefix("local_") && id.count > 6 && id.count <= 64 && id.dropFirst(6).allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
	}
}
