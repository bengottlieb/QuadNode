import Foundation

/// A line-based diff between two strings (stdlib `CollectionDifference`, no context trimming).
public struct TextDiff: Sendable, Hashable {
	public enum Kind: Sendable, Hashable {
		case unchanged, removed, added
	}

	public struct Line: Sendable, Hashable {
		public let kind: Kind
		public let text: String
	}

	public let lines: [Line]

	public init(old: String, new: String) {
		let oldLines = Self.lines(old)
		let newLines = Self.lines(new)
		let difference = newLines.difference(from: oldLines)
		var removed = Set<Int>()
		var inserted = Set<Int>()
		for change in difference {
			switch change {
			case .remove(let offset, _, _): removed.insert(offset)
			case .insert(let offset, _, _): inserted.insert(offset)
			}
		}

		var result: [Line] = []
		var oldIndex = 0
		var newIndex = 0
		while oldIndex < oldLines.count || newIndex < newLines.count {
			if oldIndex < oldLines.count, removed.contains(oldIndex) {
				result.append(Line(kind: .removed, text: oldLines[oldIndex]))
				oldIndex += 1
			} else if newIndex < newLines.count, inserted.contains(newIndex) {
				result.append(Line(kind: .added, text: newLines[newIndex]))
				newIndex += 1
			} else {
				if newIndex < newLines.count { result.append(Line(kind: .unchanged, text: newLines[newIndex])) }
				oldIndex += 1
				newIndex += 1
			}
		}
		lines = result
	}

	/// An empty string has no lines (so creating a file shows only additions), and a final newline
	/// ends the last line rather than starting an empty one.
	static func lines(_ text: String) -> [String] {
		guard !text.isEmpty else { return [] }
		let body = text.hasSuffix("\n") ? String(text.dropLast()) : text
		return body.components(separatedBy: "\n")
	}

	public var addedCount: Int { lines.count(where: { $0.kind == .added }) }
	public var removedCount: Int { lines.count(where: { $0.kind == .removed }) }
}
