import Foundation
import QuadModels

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
	/// The desktop records for each CLI session ID, including profile, local ID and archive status.
	func desktopSessions() async -> DesktopAppLink.Index
	/// Moves the session's transcript (and its folder of subagent transcripts and tool results) to the Trash.
	/// Refuses while a running process has the session open.
	func delete(_ session: SessionSummary) async throws
}

public extension SessionStore {
	/// Default: never fires.
	func changes() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
	/// Default: no detailed statuses.
	func processStatuses(for sessions: [SessionSummary]) async -> [String: SessionProcessStatus] { [:] }
	/// Default: none.
	func desktopSessions() async -> DesktopAppLink.Index { [:] }
	/// Default: not supported.
	func delete(_ session: SessionSummary) async throws { throw SessionStoreError.notImplemented }
}

public enum SessionStoreError: LocalizedError, Sendable {
	case notImplemented
	case unreadable(URL)
	/// A running process has the session open.
	case sessionInUse
	/// The file isn't a transcript directly inside a project folder of the store.
	case notATranscript(URL)

	public var errorDescription: String? {
		switch self {
		case .notImplemented: "This isn't supported for this session."
		case .unreadable(let url): "Couldn't read \(url.lastPathComponent)."
		case .sessionInUse: "The session is open in a running process. Close it there first."
		case .notATranscript(let url): "\(url.path(percentEncoded: false)) isn't a session transcript in the projects folder."
		}
	}
}

public enum ProjectFolder {
	/// The folder name the CLI uses under `~/.claude/projects` for a cwd: every character
	/// outside `[A-Za-z0-9]` becomes `-` (so `/Users/me/.x` becomes `-Users-me--x`).
	public static func encodedName(for cwd: String) -> String {
		String(cwd.map { $0.isASCII && ($0.isLetter || $0.isNumber) ? $0 : "-" })
	}
}
