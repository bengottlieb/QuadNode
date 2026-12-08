import Foundation

/// The desktop app's saved and live evidence for opening a CLI session.
public enum DesktopAppLink {
	/// A CLI session can appear in several desktop profiles, each with its own local ID.
	public typealias Index = [String: Set<Session>]

	public struct Session: Sendable, Hashable {
		public var desktopId: String
		public var isArchived: Bool
		/// The desktop app's user-data directory, containing `claude-code-sessions`.
		public var profileDirectory: URL?
		/// Filed under an account other than the one its profile is signed in to, so the desktop app can't show it.
		public var isOtherAccount: Bool
		/// The local ID of the session it was started from (`spawnedFrom.sessionId`), if any.
		public var parentDesktopId: String?

		public init(desktopId: String, isArchived: Bool = false, profileDirectory: URL? = nil, isOtherAccount: Bool = false, parentDesktopId: String? = nil) {
			self.desktopId = desktopId
			self.isArchived = isArchived
			self.profileDirectory = profileDirectory
			self.isOtherAccount = isOtherAccount
			self.parentDesktopId = parentDesktopId
		}
	}

	public struct Destination: Sendable, Hashable {
		public let url: URL
		/// Nil when the local ID is known but its desktop profile is uncertain.
		public let profileDirectory: URL?

		public init(url: URL, profileDirectory: URL? = nil) {
			self.url = url
			self.profileDirectory = profileDirectory
		}
	}

	public static func destinations(for session: SessionSummary, index: Index) -> [Destination] {
		guard session.provider == .claude else { return [] }
		let hosts = liveIds(for: session)
		guard !hosts.isEmpty else { return destinations(cliSessionId: session.rawID, index: index) }
		return hosts.sorted().flatMap { destinations(cliSessionId: session.rawID, hostSessionId: $0, index: index) }
	}

	/// A verified live owner may supply either its local ID or its profile, or both.
	public static func destinations(cliSessionId: String, hostSessionId: String? = nil, profileDirectory: URL? = nil, index: Index) -> [Destination] {
		// A verified running profile keeps its own records; elsewhere other-account records can't be opened.
		var sessions = (index[cliSessionId] ?? []).filter { profileDirectory != nil || !$0.isOtherAccount }
		if let profileDirectory {
			let path = profileDirectory.standardizedFileURL.resolvingSymlinksInPath().path
			sessions = sessions.filter { $0.profileDirectory?.standardizedFileURL.resolvingSymlinksInPath().path == path }
		}
		if let hostSessionId, let url = url(hostSessionId: hostSessionId) {
			if let profileDirectory { return [Destination(url: url, profileDirectory: profileDirectory)] }
			let matching = sessions.filter { $0.desktopId == hostSessionId }
			let profile = matching.first?.profileDirectory
			let unique = matching.allSatisfy { $0.profileDirectory == profile }
			return [Destination(url: url, profileDirectory: unique ? profile : nil)]
		}
		let choices = Set(sessions.compactMap { session in
			url(hostSessionId: session.desktopId).map { Destination(url: $0, profileDirectory: session.profileDirectory) }
		})
		if choices.count > 1, let first = choices.first, choices.allSatisfy({ $0.url == first.url }) {
			// The same link works in each profile; the default link handler can ask which one.
			return [Destination(url: first.url)]
		}
		return choices.sorted {
			let lhs = $0.profileDirectory?.path ?? "", rhs = $1.profileDirectory?.path ?? ""
			return lhs == rhs ? $0.url.absoluteString < $1.url.absoluteString : lhs < rhs
		}
	}

	public static func hostSessionId(for session: SessionSummary, index: Index) -> String? {
		let choices = destinations(for: session, index: index)
		return choices.count == 1 ? choices[0].url.lastPathComponent : nil
	}

	/// Suppress the session's pending ask only if all matching records mark it archived.
	public static func isArchived(for session: SessionSummary, index: Index) -> Bool {
		guard session.provider == .claude, var matches = index[session.rawID] else { return false }
		let hosts = liveIds(for: session)
		if !hosts.isEmpty {
			matches = matches.filter { hosts.contains($0.desktopId) }
			guard Set(matches.map(\.desktopId)) == hosts else { return false }
		}
		return !matches.isEmpty && matches.allSatisfy(\.isArchived)
	}

	private static func liveIds(for session: SessionSummary) -> Set<String> {
		var hosts = session.desktopHostSessionIds.filter(isLocalId)
		if let host = session.owner?.hostSessionId, isLocalId(host) { hosts.insert(host) }
		return hosts
	}

	public static func url(hostSessionId: String) -> URL? {
		guard isLocalId(hostSessionId) else { return nil }
		return URL(string: "claude://claude.ai/epitaxy/\(hostSessionId)")
	}

	/// `local_` followed by letters, digits and dashes (a UUID), so it's safe in a URL path.
	static func isLocalId(_ id: String) -> Bool {
		id.hasPrefix("local_") && id.count > 6 && id.count <= 64 && id.dropFirst(6).allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
	}
}
