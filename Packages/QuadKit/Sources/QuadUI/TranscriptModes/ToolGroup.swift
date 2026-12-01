import Foundation
import QuadModels

/// Consecutive tool calls shown as one line in Compact mode, e.g. "Read 3 files, edited Foo.swift +12 −3".
struct ToolGroup: Sendable, Hashable, Identifiable {
	let id: String
	let calls: [ToolCall]

	/// Phrases for each kind of call in order of first use; more than three kinds read as "Ran N tools".
	var title: String {
		let phrases = ToolPhrase.Category.grouped(calls).map { ToolPhrase.phrase($0.category, calls: $0.calls) }
		guard phrases.count <= 3 else { return "Ran \(calls.count) tools" }
		return phrases.enumerated().map { $0.offset == 0 ? $0.element : $0.element.lowercasedFirst }.joined(separator: ", ")
	}

	var systemImage: String {
		let names = Set(calls.map(\.name))
		return names.count == 1 ? ToolDisplay.systemImage(for: calls[0].name) : "wrench.and.screwdriver"
	}

	var isRunning: Bool { calls.contains { $0.result == nil } }
	var failedCount: Int { calls.count(where: \.isError) }

	/// Lines added and removed by the group's edits (failed edits didn't apply).
	var lineCounts: (added: Int, removed: Int) {
		let diffs = calls.filter { !$0.isError }.flatMap(\.diffs)
		return (diffs.reduce(0) { $0 + $1.diff.addedCount }, diffs.reduce(0) { $0 + $1.diff.removedCount })
	}
}

extension String {
	/// "Read 3 files" → "read 3 files"; keeps "Ran `swift test`" style text after the verb as it is.
	var lowercasedFirst: String {
		guard let first else { return self }
		return first.lowercased() + dropFirst()
	}
}
