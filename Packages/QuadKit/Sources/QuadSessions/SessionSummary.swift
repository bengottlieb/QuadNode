import Foundation
import QuadModels

public enum SessionProvider: String, Sendable, Hashable {
	case claude, codex
	/// A session on another node (`SessionSummary.remote`, whose `agent` is the provider running it there). Only looked
	/// at here: every code path that reads, resumes, hosts or deletes a session allows `.claude` (or `.codex`) by name.
	case remote
}

/// A session transcript as listed in the browser.
public struct SessionSummary: Sendable, Hashable, Identifiable {
	/// Stable organizer and selection key. Existing file-backed sessions retain their original IDs.
	public let id: String
	/// The provider's own session ID, used when requesting its history.
	public let rawID: String
	public let provider: SessionProvider
	public let fileURL: URL?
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
	/// The `ask` of the newest turn-ending wrap_up call, while no typed prompt follows it (desktop-app sessions), or the
	/// first question of an AskUserQuestion call no tool_result or typed prompt follows yet.
	public var pendingAsk: String?
	/// When `pendingAsk` is an unanswered AskUserQuestion call's first question: that call's tool_use id. Local only
	/// (not published); answering it by taking the session over may skip the owner's wait on it (`TakeOverBlocker`).
	public var pendingQuestionID: String?
	/// The user archived the session in the desktop app (set from `DesktopAppLink.index`); an archived session
	/// isn't waiting for an answer to its pending ask.
	public var isArchived = false
	/// Hidden in QuadNode: a copy of `SessionMetadata.isHidden` the workspace sets on its listed sessions, so the status
	/// rules, which only see the summary, ignore its pending ask as they do for an archived one.
	public var isHidden = false
	/// The `id` of the session it was started from (the desktop app's `spawnedFrom`; for a remote session, as its node
	/// published it), so lists can nest it under that session (`SessionNesting`).
	public var parentID: String?
	/// The session was started by a scheduled task or an unattended worker.
	public var isAutomation = false
	/// Non-nil when a running CLI process owns this session; it must then be shown read-only.
	public var owner: LiveSessionRecord?
	/// Local IDs reported by every live desktop process with this session open.
	public var desktopHostSessionIds: Set<String> = []
	/// The session on another node, as that node published it; set exactly when `provider` is `.remote`.
	public let remote: RemoteSession?

	public init(id: String, fileURL: URL, cwd: String? = nil, title: String? = nil, lastPrompt: String? = nil, modified: Date, owner: LiveSessionRecord? = nil, gitBranch: String? = nil, costUSD: Double? = nil, pendingAsk: String? = nil) {
		self.id = id
		rawID = id
		provider = .claude
		self.fileURL = fileURL
		self.cwd = cwd
		self.title = title
		self.lastPrompt = lastPrompt
		self.modified = modified
		self.owner = owner
		self.gitBranch = gitBranch
		self.costUSD = costUSD
		self.pendingAsk = pendingAsk
		remote = nil
	}

	public init(codexID: String, cwd: String? = nil, title: String? = nil, lastPrompt: String? = nil, modified: Date, gitBranch: String? = nil) {
		id = "codex:" + codexID
		rawID = codexID
		provider = .codex
		fileURL = nil
		self.cwd = cwd
		self.title = title
		self.lastPrompt = lastPrompt
		self.modified = modified
		self.gitBranch = gitBranch
		remote = nil
	}

	/// Only the agent CLI's own transcripts nothing else has open can be continued here.
	public var isReadOnly: Bool { provider != .claude || owner != nil }

	/// On another node (`remote`).
	public var isRemote: Bool { remote != nil }
}
