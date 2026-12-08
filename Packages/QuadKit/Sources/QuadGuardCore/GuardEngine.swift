import Foundation
import QuadModels

/// The guard's logic for one hook call, given the owning CLI process. Fails open: missing or
/// unreadable state, a missing or replaced transcript, or a malformed input all allow.
public struct GuardEngine: Sendable {
	public let store: GuardStore
	/// This process's `CLAUDE_CODE_ENTRYPOINT` (written as `entrypoint` on its entries), if known.
	public var ownEntrypoint: String?
	/// How long a re-sent blocked prompt goes through.
	public var escapeWindow: TimeInterval = 120
	/// At most this many bytes from the transcript's end are read.
	public var scanLimit: UInt64 = 8 << 20

	public init(store: GuardStore, ownEntrypoint: String? = nil) {
		self.store = store
		self.ownEntrypoint = ownEntrypoint
	}

	public func handle(_ event: SessionGuard.Event, input: HookInput, pid: Int32, now: Date = .now) -> GuardDecision {
		// Before anything else, even without a transcript path: a moved session refuses every prompt.
		if event == .prompt, let moved = movedDecision(sessionId: input.sessionId) { return moved }
		guard let sessionId = input.sessionId, let path = input.transcriptPath, !path.isEmpty else { return .allow }
		switch event {
		case .sessionStart:
			sessionStarted(sessionId: sessionId, path: path, source: input.source, pid: pid, now: now)
			return .allow
		case .stop:
			let snapshot = TranscriptSnapshot.of(path)
			var record = store.load(sessionId: sessionId, pid: pid) ?? GuardRecord(sessionId: sessionId, pid: pid, snapshot: snapshot, now: now)
			if record.matches(snapshot), let snapshot {
				if hasForeignTurn(record, path: path, snapshot: snapshot, promptId: input.promptId) { record.sawForeignTurn = true }
				record.offset = snapshot.size
				record.inode = snapshot.inode
				record.updatedAt = now
			} else {
				record.advance(to: snapshot, now: now)
			}
			store.save(record)
			return .allow
		case .prompt:
			return promptSubmitted(input, sessionId: sessionId, path: path, pid: pid, now: now)
		case .sessionEnd:
			sessionEnded(input)
			return .allow
		}
	}

	/// SessionEnd runs after the exiting process wrote its last rows (a refused prompt's notice and its
	/// exit checkpoint), so a dead end it leaves is repaired here and the next plain resume loads the newer
	/// turns. Needs no owner or record; a no-op unless the dead end is positively detected.
	public func sessionEnded(_ input: HookInput) {
		guard let sessionId = input.sessionId, let path = input.transcriptPath, !path.isEmpty else { return }
		_ = StaleBranchRepair.repairIfNeeded(path: path, sessionId: sessionId, scanLimit: scanLimit)
	}

	/// A new process (startup/resume) or a new session in this process (`/clear`) is loading the
	/// transcript. `compact` keeps the old record: compacting doesn't read other processes' turns.
	/// On `resume` a dead end left by a refused prompt is repaired for later resumes, but this process
	/// already loaded it (the hook runs after the CLI read the transcript), so its next prompt is blocked
	/// with `staleBranchReason`.
	private func sessionStarted(sessionId: String, path: String, source: String?, pid: Int32, now: Date) {
		store.removeDeadRecords()
		guard source != "compact" else { return }
		let snapshot = TranscriptSnapshot.of(path)
		var record = GuardRecord(sessionId: sessionId, pid: pid, snapshot: snapshot, now: now)
		if source == "resume", snapshot != nil, StaleBranchRepair.repairIfNeeded(path: path, sessionId: sessionId, scanLimit: scanLimit) != .notNeeded {
			record.loadedStaleBranch = true
		}
		store.save(record)
	}

	private func promptSubmitted(_ input: HookInput, sessionId: String, path: String, pid: Int32, now: Date) -> GuardDecision {
		let snapshot = TranscriptSnapshot.of(path)
		guard var record = store.load(sessionId: sessionId, pid: pid), record.matches(snapshot), let snapshot else {
			var fresh = GuardRecord(sessionId: sessionId, pid: pid, snapshot: snapshot, now: now)
			fresh.addOwnPrompt(input.promptId)
			store.save(fresh)
			return .allow
		}
		let foreign = record.sawForeignTurn == true || hasForeignTurn(record, path: path, snapshot: snapshot, promptId: input.promptId)
		let stale = record.loadedStaleBranch == true
		let hash = PromptHash.of(input.prompt ?? "")
		if foreign || stale, !isResend(hash, of: record.blocked, now: now) {
			if foreign { record.sawForeignTurn = true }
			record.blocked = GuardRecord.BlockedPrompt(hash: hash, at: now)
			record.updatedAt = now
			store.save(record)
			return .block(reason: foreign ? SessionGuard.blockReason : SessionGuard.staleBranchReason)
		}
		record.advance(to: snapshot, now: now)
		record.addOwnPrompt(input.promptId)
		store.save(record)
		return .allow
	}

	private func hasForeignTurn(_ record: GuardRecord, path: String, snapshot: TranscriptSnapshot, promptId: String?) -> Bool {
		let lines = TranscriptTailReader.lines(path: path, from: record.offset, to: snapshot.size, limit: scanLimit)
		let own = Set(record.ownPromptIds + [promptId].compactMap(\.self))
		return ForeignTurns.found(in: lines.compactMap(TurnEntry.parse), sessionId: record.sessionId, ownPromptIds: own, ownEntrypoint: ownEntrypoint)
	}

	private func isResend(_ hash: String, of blocked: GuardRecord.BlockedPrompt?, now: Date) -> Bool {
		guard let blocked else { return false }
		return blocked.hash == hash && now.timeIntervalSince(blocked.at) <= escapeWindow && now >= blocked.at
	}
}
