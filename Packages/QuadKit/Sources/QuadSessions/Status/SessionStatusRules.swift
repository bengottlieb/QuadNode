import Foundation
import QuadModels

/// Everything known about one session at one moment; `SessionStatusRules.status(_:)` turns it into a status.
public struct SessionStatusInput: Sendable {
	public var summary: SessionSummary
	/// The newest registry record for the session, alive or not.
	public var record: LiveSessionRecord?
	public var isOwnerAlive: Bool
	/// The owner is a child of this QuadNode process.
	public var isOwnedByQuadNode: Bool
	public var transcript: TranscriptActivity
	public var subagents: [SessionProcessStatus.SubagentActivity]
	public var processes: [ChildProcess]
	public var cpuPercent: Double?
	public var now: Date
	/// The transcript file's modification date: any write, including untimestamped metadata lines, which
	/// `summary.modified` (the newest entry's timestamp) doesn't see. Feeds the stalled and take-over quiet checks.
	public var transcriptWrittenAt: Date?

	public init(summary: SessionSummary, record: LiveSessionRecord? = nil, isOwnerAlive: Bool = false, isOwnedByQuadNode: Bool = false, transcript: TranscriptActivity = TranscriptActivity(), subagents: [SessionProcessStatus.SubagentActivity] = [], processes: [ChildProcess] = [], cpuPercent: Double? = nil, now: Date = .now) {
		self.summary = summary
		self.record = record
		self.isOwnerAlive = isOwnerAlive
		self.isOwnedByQuadNode = isOwnedByQuadNode
		self.transcript = transcript
		self.subagents = subagents
		self.processes = processes
		self.cpuPercent = cpuPercent
		self.now = now
	}
}

/// Phase derivation and the take-over rule (docs/protocol.md, "Session status signals").
public enum SessionStatusRules {
	/// The owner must have been idle, and the transcript untouched, this long before a take-over.
	public static let quietPeriod: TimeInterval = 5
	/// A busy owner with no transcript writes (its own or a subagent's), no tool command and under `stalledCPU` for
	/// this long is shown as stalled.
	public static let stalledAfter: TimeInterval = 15 * 60
	public static let stalledCPU = 2.0

	/// A session without a live owner, from its summary alone (no polling).
	public static func inactive(_ summary: SessionSummary, now: Date = .now) -> SessionProcessStatus {
		var status = SessionProcessStatus(phase: summary.waitsOnAsk(activity: .idle, now: now) ? .waitingForYou : .inactive)
		status.waitingReason = status.phase == .waitingForYou ? summary.pendingAsk : nil
		status.costUSD = summary.costUSD
		status.lastActivityAt = summary.modified
		return status
	}

	public static func status(_ input: SessionStatusInput) -> SessionProcessStatus {
		guard let record = input.record else { return inactive(input.summary, now: input.now) }
		let owner = SessionProcessStatus.Owner(record: record, isQuadNode: input.isOwnedByQuadNode)
		var status = detail(input)
		guard input.isOwnerAlive else {
			status.phase = .stale
			status.staleOwner = owner
			return status
		}
		status.owner = owner
		status.processes = input.processes
		status.cpuPercent = input.cpuPercent
		status.subagents = input.subagents
		status.backgroundTasks = input.transcript.backgroundTasks.filter { task in
			guard let started = task.startedAt, let processStart = record.startedDate else { return true }
			return started >= processStart.addingTimeInterval(-1)
		}
		decidePhase(&status, record: record, input: input)
		status.canTakeOver = input.transcript.openTools.isEmpty && canTakeOver(status, now: input.now)
		return status
	}

	/// Transcript-derived details shared by every phase.
	static func detail(_ input: SessionStatusInput) -> SessionProcessStatus {
		var status = SessionProcessStatus(phase: .inactive)
		let transcript = input.transcript
		status.turnStartedAt = transcript.turnStartedAt
		status.lastActivityAt = ([transcript.lastEntryAt, input.summary.modified, input.transcriptWrittenAt] + input.subagents.map(\.lastActivityAt)).compactMap { $0 }.max()
		status.model = transcript.model
		status.costUSD = transcript.costUSD ?? input.summary.costUSD
		status.contextTokens = transcript.contextTokens
		status.lastCompactionAt = transcript.lastCompactionAt
		status.apiError = transcript.apiError
		status.taskList = transcript.taskList
		return status
	}
}
