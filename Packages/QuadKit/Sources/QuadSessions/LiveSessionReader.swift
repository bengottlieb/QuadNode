import Foundation
import QuadModels

#if os(macOS)
	/// Reads `~/.claude/sessions/<pid>.json`. Only `.json` files are opened: the sibling `<pid>.<hash>.key`
	/// files are secrets. Files left behind by processes that died are ignored.
	enum LiveSessionReader {
		static func records(in directory: URL) -> [LiveSessionRecord] {
			allRecords(in: directory).filter { isRunning($0.pid) }
		}

		/// Every record, including those left behind by processes that died.
		static func allRecords(in directory: URL) -> [LiveSessionRecord] {
			let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
			return files.filter { $0.pathExtension == "json" }.compactMap { url in
				guard let data = try? Data(contentsOf: url) else { return nil }
				return try? JSONDecoder().decode(LiveSessionRecord.self, from: data)
			}
		}

		/// `kill(pid, 0)` probes without signalling; EPERM means the process exists but belongs to someone else.
		static func isRunning(_ pid: Int32) -> Bool {
			guard pid > 0 else { return false }
			return kill(pid, 0) == 0 || errno == EPERM
		}

		/// Owner per session id; when several live processes claim one session, the most recently updated wins.
		static func owners(_ records: [LiveSessionRecord]) -> [String: LiveSessionRecord] {
			Dictionary(records.map { ($0.sessionId, $0) }) { first, second in
				(first.updatedAt ?? 0) >= (second.updatedAt ?? 0) ? first : second
			}
		}
	}
#endif
