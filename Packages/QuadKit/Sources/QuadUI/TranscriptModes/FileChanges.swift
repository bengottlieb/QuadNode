import Foundation
import QuadModels

/// Every successful edit to one file across the session, in order, for the Changes mode.
struct FileChanges: Sendable, Hashable, Identifiable {
	struct Change: Sendable, Hashable, Identifiable {
		let id: String
		/// The turn that made it, and that turn's id to scroll to.
		let turnNumber: Int
		let turnId: String
		let toolName: String
		let diff: TextDiff
	}

	let path: String
	let changes: [Change]

	var id: String { path }
	var added: Int { changes.reduce(0) { $0 + $1.diff.addedCount } }
	var removed: Int { changes.reduce(0) { $0 + $1.diff.removedCount } }

	/// Files in order of their first edit. Edits whose tool call failed didn't change anything and are left out;
	/// a MultiEdit contributes one change per replacement.
	static func changes(_ rows: [TranscriptRow]) -> [FileChanges] {
		var order: [String] = []
		var byPath: [String: [Change]] = [:]
		for turn in TranscriptTurn.turns(rows) {
			for call in turn.toolCalls where !call.isError {
				for (index, fileDiff) in call.diffs.enumerated() {
					if byPath[fileDiff.path] == nil { order.append(fileDiff.path) }
					let change = Change(id: "\(call.id)#\(index)", turnNumber: turn.number, turnId: turn.id, toolName: call.name, diff: fileDiff.diff)
					byPath[fileDiff.path, default: []].append(change)
				}
			}
		}
		return order.map { FileChanges(path: $0, changes: byPath[$0] ?? []) }
	}
}
