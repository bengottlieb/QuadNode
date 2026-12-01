import Foundation
import QuadModels

#if os(macOS)
	/// Computes `SessionProcessStatus` for sessions that have a registry record (`~/.claude/sessions/<pid>.json`),
	/// live or stale. Cheap enough to call every second or two: the registry is a handful of small files, each
	/// transcript is read incrementally (its last `tailBytes` first, then only what was appended), subagent files are
	/// opened only while a subagent runs, and the process tree comes from libproc. Read-only. docs/protocol.md,
	/// "Session status signals".
	public actor SessionStatusMonitor {
		static let tailBytes: UInt64 = 1 << 20
		static let subagentTailBytes: UInt64 = 256 << 10

		struct Tracked {
			var tail: TranscriptTail
			var activity = TranscriptActivity()
			var subagents: [String: Subagent] = [:]
		}

		struct Subagent {
			var tail: TranscriptTail
			var activity = TranscriptActivity(isSubagent: true)
		}

		let sessionsDirectory: URL
		var tracked: [String: Tracked] = [:]
		/// The previous CPU-time reading per pid, for `cpuPercent`.
		var cpuReadings: [Int32: (seconds: Double, at: Date)] = [:]

		public init(sessionsDirectory: URL) {
			self.sessionsDirectory = sessionsDirectory
		}

		/// Statuses of the `sessions` that have a registry record, keyed by session id. Sessions left out have no
		/// owner: use `SessionStatusRules.inactive(_:)`.
		public func statuses(for sessions: [SessionSummary], now: Date = .now) -> [String: SessionProcessStatus] {
			let all = LiveSessionReader.allRecords(in: sessionsDirectory)
			let records = Self.ownerRecords(all)
			var result: [String: SessionProcessStatus] = [:]
			for session in sessions {
				guard let record = records[session.id] else { continue }
				var status = status(of: session, record: record, now: now)
				status.otherOwners = Self.otherOwners(of: record, in: all)
				result[session.id] = status
			}
			tracked = tracked.filter { result[$0.key] != nil }
			let pids = Set(records.values.map(\.pid))
			cpuReadings = cpuReadings.filter { pids.contains($0.key) }
			return result
		}

		func status(of session: SessionSummary, record: LiveSessionRecord, now: Date) -> SessionProcessStatus {
			let alive = ProcessInspector.isProcess(record.pid, startedAround: record.startedDate)
			let activity = transcriptActivity(session)
			var input = SessionStatusInput(summary: session, record: record, isOwnerAlive: alive, transcript: activity, now: now)
			input.transcriptWrittenAt = Self.modificationDate(of: session.fileURL)
			guard alive else { return SessionStatusRules.status(input) }
			let root = ProcessInspector.sample(record.pid)
			input.isOwnedByQuadNode = root?.parentPid == getpid()
			input.processes = ProcessTree.children(of: record.pid, rootStartedAt: root?.startedAt, in: ProcessInspector.descendants(of: record.pid))
			input.cpuPercent = cpuPercent(record.pid, now: now)
			input.subagents = subagents(session, activity: activity)
			return SessionStatusRules.status(input)
		}

		/// One record per session: a live one if any, else the most recently updated.
		static func ownerRecords(_ records: [LiveSessionRecord]) -> [String: LiveSessionRecord] {
			Dictionary(records.map { ($0.sessionId, $0) }) { first, second in
				let firstAlive = LiveSessionReader.isRunning(first.pid), secondAlive = LiveSessionReader.isRunning(second.pid)
				if firstAlive != secondAlive { return firstAlive ? first : second }
				return (first.updatedAt ?? 0) >= (second.updatedAt ?? 0) ? first : second
			}
		}

		/// The other live processes registered for `record`'s session.
		static func otherOwners(of record: LiveSessionRecord, in records: [LiveSessionRecord]) -> [SessionProcessStatus.Owner] {
			records.filter { $0.sessionId == record.sessionId && $0.pid != record.pid && ProcessInspector.isProcess($0.pid, startedAround: $0.startedDate) }.map { other in
				SessionProcessStatus.Owner(record: other, isQuadNode: ProcessInspector.sample(other.pid)?.parentPid == getpid())
			}
		}

		func cpuPercent(_ pid: Int32, now: Date) -> Double? {
			guard let seconds = ProcessInspector.cpuSeconds(pid) else { return nil }
			defer { cpuReadings[pid] = (seconds, now) }
			guard let previous = cpuReadings[pid], now > previous.at else { return nil }
			return max(0, seconds - previous.seconds) / now.timeIntervalSince(previous.at) * 100
		}
	}
#endif
