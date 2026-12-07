import Foundation
import QuadModels

/// Consecutive tool calls shown as one line in Compact mode, e.g. "Read 3 files, edited Foo.swift +12 −3".
struct ToolGroup: Sendable, Hashable, Identifiable {
	let id: String
	let calls: [ToolCall]

	/// The first three kinds of call as phrases, in order of first use ("Read 3 files, edited Foo.swift"), and
	/// the number of calls of the other kinds ("and 4 more actions").
	var summary: (phrases: String, moreCount: Int) {
		let groups = ToolPhrase.Category.grouped(calls)
		let phrases = groups.prefix(3).map { ToolPhrase.phrase($0.category, calls: $0.calls) }
		let text = phrases.enumerated().map { $0.offset == 0 ? $0.element : $0.element.lowercasedFirst }.joined(separator: ", ")
		return (text, groups.dropFirst(3).reduce(0) { $0 + $1.calls.count })
	}

	var title: String {
		let (phrases, more) = summary
		return more == 0 ? phrases : phrases + " " + Self.more(more)
	}

	static func more(_ count: Int) -> String {
		count == 1 ? "and 1 more action" : "and \(count) more actions"
	}

	/// Images the calls returned (screenshots) that can be shown, for thumbnails.
	var images: [InlineImage] { calls.flatMap { $0.result?.images ?? [] }.compactMap(\.self) }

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
