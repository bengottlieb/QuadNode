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
			let records = Dictionary(grouping: all, by: \.sessionId)
			var result: [String: SessionProcessStatus] = [:]
			for session in sessions {
				let url = session.fileURL
				guard let owners = records[session.id] else { continue }
				let statuses = owners.sorted { ($0.updatedAt ?? 0) > ($1.updatedAt ?? 0) }.map {
					status(of: session, transcriptURL: url, record: $0, now: now)
				}
				let live = statuses.filter { $0.owner != nil }
				// Show the live process blocking takeover, so the reason names the right app.
				guard var primary = live.first(where: { !$0.canTakeOver }) ?? live.first ?? statuses.first else { continue }
				primary.otherOwners = live.compactMap(\.owner).filter { $0.pid != primary.owner?.pid }
				result[session.id] = primary
			}
			tracked = tracked.filter { result[$0.key] != nil }
			let pids = Set(all.map(\.pid))
			cpuReadings = cpuReadings.filter { pids.contains($0.key) }
			return result
		}

		func status(of session: SessionSummary, transcriptURL: URL, record: LiveSessionRecord, now: Date) -> SessionProcessStatus {
			let alive = ProcessInspector.isProcess(record.pid, startedAround: record.startedDate)
			let activity = transcriptActivity(session.id, fileURL: transcriptURL)
			var input = SessionStatusInput(summary: session, record: record, isOwnerAlive: alive, transcript: activity, now: now)
			input.transcriptWrittenAt = Self.modificationDate(of: transcriptURL)
			guard alive else { return SessionStatusRules.status(input) }
			let root = ProcessInspector.sample(record.pid)
			input.isOwnedByQuadNode = root?.parentPid == getpid()
			input.processes = ProcessTree.children(of: record.pid, rootStartedAt: root?.startedAt, in: ProcessInspector.descendants(of: record.pid))
			input.cpuPercent = cpuPercent(record.pid, now: now)
			input.subagents = subagents(session.id, fileURL: transcriptURL, activity: activity)
			var status = SessionStatusRules.status(input)
			if root == nil || record.startedDate == nil || input.transcriptWrittenAt == nil { status.canTakeOver = false }
			return status
		}

		func cpuPercent(_ pid: Int32, now: Date) -> Double? {
			guard let seconds = ProcessInspector.cpuSeconds(pid) else { return nil }
			defer { cpuReadings[pid] = (seconds, now) }
			guard let previous = cpuReadings[pid], now > previous.at else { return nil }
			return max(0, seconds - previous.seconds) / now.timeIntervalSince(previous.at) * 100
		}
	}
#endif
