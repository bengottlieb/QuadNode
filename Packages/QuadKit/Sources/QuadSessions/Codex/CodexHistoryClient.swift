import Foundation
import QuadModels

#if os(macOS)
	/// Reads local session history over the CLI's app-server protocol.
	public struct CodexHistoryClient: CodexHistoryReading {
		private let transport: CodexHistoryTransport

		public init() { transport = CodexHistoryTransport() }

		init(executable: URL, environment: [String: String]) {
			transport = CodexHistoryTransport(executable: executable, environment: environment)
		}

		public func sessions() async throws -> [SessionSummary] {
			var sessions = [String: SessionSummary]()
			for archived in [true, false] {
				let params: [String: JSONValue] = ["archived": .bool(archived), "sortKey": .string("updated_at"),
					"useStateDbOnly": .bool(true), "modelProviders": .array([]), "limit": .number(100)]
				try await pages("thread/list", params) { row in
					guard let id = row["id"]?.stringValue, let updated = row["updatedAt"]?.doubleValue else { return }
					let preview = row["preview"]?.stringValue.map(TranscriptScanner.truncated)
					let title = [row["name"]?.stringValue, preview].compactMap { $0 }.first { !$0.isEmpty }
					var session = SessionSummary(codexID: id, cwd: row["cwd"]?.stringValue,
						title: title,
						modified: Date(timeIntervalSince1970: updated), gitBranch: row["gitInfo"]?["branch"]?.stringValue)
					session.isArchived = archived
					session.isAutomation = row["threadSource"]?.stringValue == "automation"
					sessions[id] = session
				}
			}
			return sessions.values.sorted { $0.modified > $1.modified }
		}

		public func items(for id: String) async throws -> [TranscriptItem] {
			let params: [String: JSONValue] = ["threadId": .string(id), "sortDirection": .string("asc")]
			var items = [TranscriptItem]()
			do {
				try await pages("thread/items/list", params.merging(["limit": .number(100)]) { $1 }) { entry in
					guard let item = entry["item"], let turn = entry["turnId"]?.stringValue else { throw CodexHistoryError.invalidReply }
					let start = entry["startedAtMs"]?.doubleValue.map { Date(timeIntervalSince1970: $0 / 1000) }
					let end = entry["completedAtMs"]?.doubleValue.map { Date(timeIntervalSince1970: $0 / 1000) }
					items += CodexHistoryItem.decode(item, turnID: turn, date: start ?? end, completedAt: end)
				}
				return items
			} catch let error as CodexHistoryError where error.unsupportedHistoryMethod {
				items.removeAll()
			}

			// Legacy sessions expose their items inside full turns.
			do {
				try await pages("thread/turns/list", params.merging(["limit": .number(8), "itemsView": .string("full")]) { $1 }) { turn in
					items += try Self.decodeTurn(turn)
				}
				return items
			} catch let error as CodexHistoryError where error.unsupportedHistoryMethod {
				let result = try await transport.request("thread/read", ["threadId": .string(id), "includeTurns": .bool(true)])
				guard let turns = result["thread"]?["turns"]?.arrayValue else { throw CodexHistoryError.invalidReply }
				return try turns.flatMap(Self.decodeTurn)
			}
		}

		private static func decodeTurn(_ turn: JSONValue) throws -> [TranscriptItem] {
			guard let id = turn["id"]?.stringValue, let items = turn["items"]?.arrayValue else { throw CodexHistoryError.invalidReply }
			let date = turn["startedAt"]?.doubleValue.map(Date.init(timeIntervalSince1970:))
			return items.flatMap { CodexHistoryItem.decode($0, turnID: id, date: date) }
		}

		private func pages(_ method: String, _ parameters: [String: JSONValue], each: (JSONValue) throws -> Void) async throws {
			var params = parameters, cursors = Set<String>()
			while true {
				try Task.checkCancellation()
				let page = try await transport.request(method, params)
				guard let rows = page["data"]?.arrayValue else { throw CodexHistoryError.invalidReply }
				try rows.forEach(each)
				guard let cursor = page["nextCursor"]?.stringValue else { return }
				guard cursors.insert(cursor).inserted else { throw CodexHistoryError.invalidReply }
				params["cursor"] = .string(cursor)
			}
		}
	}
#endif
