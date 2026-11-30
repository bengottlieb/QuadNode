import Foundation

/// Recognizes the dead end a refused prompt leaves behind. When the guard blocks a prompt, the CLI still
/// writes a `system/informational` notice chained to that process's stale leaf (and often a
/// `last-prompt` checkpoint pointing at it). A plain `--resume` then loads that stale branch, without the
/// other process's newer turns, until the other process writes again (verified on 2.1.332).
enum StaleBranch {
	struct Row {
		var uuid: String
		var parent: String?
		var isRefusedNotice: Bool
		var isTurn: Bool
	}

	/// When a process resuming now would load the stale branch (the transcript's last chained row is a
	/// refused-prompt notice, turns were added off that notice's branch after its parent, and the newest
	/// `last-prompt` checkpoint doesn't lead to them): the newest chained row on the branch that holds the
	/// newer turns, i.e. the `leafUuid` a corrective checkpoint needs. Nil otherwise, or when unsure.
	static func newerLeaf(tail lines: [Data]) -> String? {
		var rows: [Row] = []
		var checkpoint: String?
		for line in lines {
			let type = TurnEntry.leadingType(line)
			guard type == nil || type == "user" || type == "assistant" || type == "last-prompt" || type == "system" else { continue }
			guard let object = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any] else { continue }
			if object["type"] as? String == "last-prompt" { checkpoint = object["leafUuid"] as? String; continue }
			guard let row = row(object) else { continue }
			rows.append(row)
		}
		guard let notice = rows.last, notice.isRefusedNotice else { return nil }
		let index = Dictionary(rows.enumerated().map { ($1.uuid, $0) }) { first, _ in first }
		// The stale leaf: the notice's first ancestor that isn't itself a notice (one per refused prompt).
		var leafIndex = rows.count - 1
		while rows[leafIndex].isRefusedNotice {
			guard let parent = rows[leafIndex].parent, let parentIndex = index[parent], parentIndex < leafIndex else { return nil }
			leafIndex = parentIndex
		}
		let staleChain = chain(from: notice.uuid, rows: rows, index: index)
		let later = rows[(leafIndex + 1)...].filter { !staleChain.contains($0.uuid) && !$0.isRefusedNotice }
		let newer = Set(later.filter(\.isTurn).map(\.uuid))
		guard !newer.isEmpty else { return nil }
		if let checkpoint, !chain(from: checkpoint, rows: rows, index: index).isDisjoint(with: newer) { return nil }
		return later.last { !chain(from: $0.uuid, rows: rows, index: index).isDisjoint(with: newer) }?.uuid
	}

	/// Cheap pre-check on a small tail: is the last chained row a refused-prompt notice?
	static func endsWithRefusedNotice(_ lines: [Data]) -> Bool {
		for line in lines.reversed() where TurnEntry.leadingType(line) == nil {
			guard let object = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any], let row = row(object) else { continue }
			return row.isRefusedNotice
		}
		return false
	}

	private static func row(_ object: [String: Any]) -> Row? {
		guard let uuid = object["uuid"] as? String, object["isSidechain"] as? Bool != true else { return nil }
		let ending = object["promptSubmitEnding"] as? [String: Any]
		let isRefused = object["type"] as? String == "system" && ending?["promptKept"] as? Bool == false
		let isTurn = TurnEntry(object: object).map { $0.kind != .other } ?? false
		return Row(uuid: uuid, parent: object["parentUuid"] as? String, isRefusedNotice: isRefused, isTurn: isTurn)
	}

	/// `uuid` and its ancestors within the rows read.
	private static func chain(from uuid: String, rows: [Row], index: [String: Int]) -> Set<String> {
		var chain = Set<String>()
		var current: String? = uuid
		while let id = current, chain.insert(id).inserted {
			current = index[id].flatMap { rows[$0].parent }
		}
		return chain
	}
}
