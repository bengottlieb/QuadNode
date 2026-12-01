import Foundation
import QuadModels

/// A session transcript as listed in the browser.
public struct SessionSummary: Sendable, Hashable, Identifiable {
	/// The session id (the transcript's file name without `.jsonl`).
	public let id: String
	public let fileURL: URL
	/// Working directory the session ran in (from the first entry carrying `cwd`; the folder name is lossy).
	/// The CLI must be launched in this directory to resume the session.
	public var cwd: String?
	/// Latest `custom-title`, else `agent-name`, else legacy `summary`, else the first prompt (truncated).
	public var title: String?
	/// Latest `last-prompt`.
	public var lastPrompt: String?
	/// Last activity: the timestamp of the newest chained (timestamped) entry in the transcript's tail, else the file's
	/// modification date. Not the file date itself, which moves when the CLI appends untimestamped metadata
	/// (`last-prompt`, `cost-state`, ...) to an old transcript.
	public var modified: Date
	/// Newest branch recorded on a transcript entry (the CLI's `"HEAD"`, written outside a repo or when detached, is skipped).
	public var gitBranch: String?
	/// Cumulative cost from the newest `cost-state` line, if the tail has one.
	public var costUSD: Double?
	/// The `ask` of the newest turn-ending wrap_up call, while no typed prompt follows it (desktop-app sessions).
	public var pendingAsk: String?
	/// The user archived the session in the desktop app (set from `DesktopAppLink.index`); an archived session
	/// isn't waiting for an answer to its pending ask.
	public var isArchived = false
	/// Non-nil when a running CLI process owns this session; it must then be shown read-only.
	public var owner: LiveSessionRecord?

	public init(id: String, fileURL: URL, cwd: String? = nil, title: String? = nil, lastPrompt: String? = nil, modified: Date, owner: LiveSessionRecord? = nil, gitBranch: String? = nil, costUSD: Double? = nil, pendingAsk: String? = nil) {
		self.id = id
		self.fileURL = fileURL
		self.cwd = cwd
		self.title = title
		self.lastPrompt = lastPrompt
		self.modified = modified
		self.owner = owner
		self.gitBranch = gitBranch
		self.costUSD = costUSD
		self.pendingAsk = pendingAsk
	}

	public var isReadOnly: Bool { owner != nil }
}

/// Discovery, reading and live-tailing of sessions. The macOS app uses `LocalSessionStore`;
/// a future iOS remote client would provide its own conformance.
public protocol SessionStore: Sendable {
	/// All sessions, newest first.
	func sessions() async throws -> [SessionSummary]
	/// Every entry of a transcript, in file order (dead branches included; `Transcript(sessionId:entries:)` prunes them).
	func entries(for session: SessionSummary) async throws -> [TranscriptEntry]
	/// Entries appended to a transcript after the call, until cancelled. Survives truncation/replacement
	/// of the file (it is then read again from the start).
	func tail(_ session: SessionSummary) -> AsyncThrowingStream<TranscriptEntry, any Error>
	/// Records of running CLI processes (`~/.claude/sessions/<pid>.json`) whose pid is alive.
	func liveSessions() async throws -> [LiveSessionRecord]
	/// Fires (coalesced, at most about twice a second) when the session list or live ownership may have changed.
	func changes() -> AsyncStream<Void>
	/// Detailed process statuses of the `sessions` that have a live (or stale) owner, keyed by session id; cheap enough
	/// to call every second or two. Sessions left out have no owner (`SessionStatusRules.inactive(_:)`).
	func processStatuses(for sessions: [SessionSummary]) async -> [String: SessionProcessStatus]
	/// CLI session id → what the desktop app knows of it (`local_…` id, archived), for its sessions (`DesktopAppLink.index`).
	func desktopSessions() async -> [String: DesktopAppLink.Session]
}

public extension SessionStore {
	/// Default: never fires.
	func changes() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
	/// Default: no detailed statuses.
	func processStatuses(for sessions: [SessionSummary]) async -> [String: SessionProcessStatus] { [:] }
	/// Default: none.
	func desktopSessions() async -> [String: DesktopAppLink.Session] { [:] }
}

public enum SessionStoreError: Error, Sendable {
	case notImplemented
	case unreadable(URL)
}

public enum ProjectFolder {
	/// The folder name the CLI uses under `~/.claude/projects` for a cwd: every character
	/// outside `[A-Za-z0-9]` becomes `-` (so `/Users/me/.x` becomes `-Users-me--x`).
	public static func encodedName(for cwd: String) -> String {
		String(cwd.map { $0.isASCII && ($0.isLetter || $0.isNumber) ? $0 : "-" })
	}
}
