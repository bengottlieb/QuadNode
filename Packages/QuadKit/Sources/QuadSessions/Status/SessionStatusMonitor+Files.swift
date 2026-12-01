import Foundation
import QuadModels

#if os(macOS)
	extension SessionStatusMonitor {
		/// The transcript fold, advanced by whatever was appended since the last call.
		func transcriptActivity(_ session: SessionSummary) -> TranscriptActivity {
			var entry = tracked[session.id] ?? Tracked(tail: TranscriptTail(url: session.fileURL, tailBytes: Self.tailBytes))
			if let entries = try? entry.tail.read() { entry.activity.absorb(entries) }
			tracked[session.id] = entry
			return entry.activity
		}

		/// Running subagents with their own latest activity. Their files are only read while the parent transcript
		/// shows an open launch (an `Agent` call without result, or a background agent without its notification).
		func subagents(_ session: SessionSummary, activity: TranscriptActivity) -> [SessionProcessStatus.SubagentActivity] {
			guard activity.openTools.contains(where: \.isSubagent) || activity.backgroundTasks.contains(where: { $0.kind == .agent }) else {
				tracked[session.id]?.subagents.removeAll()
				return []
			}
			let directory = Self.subagentDirectory(for: session.fileURL)
			let metas = Self.metas(in: directory)
			let running = SubagentMeta.active(in: activity, metas: metas)
			var tails: [String: TranscriptActivity] = [:]
			var subagents = tracked[session.id]?.subagents ?? [:]
			for agentId in running.compactMap(\.agentId) {
				let url = directory.appending(path: "agent-\(agentId).jsonl")
				var subagent = subagents[agentId] ?? Subagent(tail: TranscriptTail(url: url, tailBytes: Self.subagentTailBytes))
				if let entries = try? subagent.tail.read() { subagent.activity.absorb(entries) }
				subagents[agentId] = subagent
				tails[agentId] = subagent.activity
			}
			tracked[session.id]?.subagents = subagents.filter { tails[$0.key] != nil }
			return SubagentMeta.active(in: activity, metas: metas, tails: tails)
		}

		/// A fresh `stat` (URL resource values can be cached).
		static func modificationDate(of url: URL) -> Date? {
			(try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
		}

		/// `<project>/<session-id>/subagents` next to `<project>/<session-id>.jsonl`.
		static func subagentDirectory(for transcript: URL) -> URL {
			transcript.deletingPathExtension().appending(path: "subagents")
		}

		static func metas(in directory: URL) -> [SubagentMeta] {
			let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
			return files.compactMap { url in
				let name = url.lastPathComponent
				guard name.hasPrefix("agent-"), name.hasSuffix(".meta.json"), let data = try? Data(contentsOf: url), let json = try? JSONLines.decode(JSONValue.self, from: data) else { return nil }
				let agentId = String(name.dropFirst("agent-".count).dropLast(".meta.json".count))
				return SubagentMeta(agentId: agentId, json: json)
			}
		}
	}
#endif
