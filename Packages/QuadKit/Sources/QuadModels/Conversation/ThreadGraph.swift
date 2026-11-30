import Foundation

extension TranscriptEntry {
	/// The previous entry in the chain; across a compact boundary, the pre-compaction leaf.
	var chainParent: String? { envelope?.parentUuid ?? envelope?.logicalParentUuid }
}

/// Parent/child links between chained entries, by index into the chained array.
struct ThreadGraph {
	let entries: [TranscriptEntry]
	var indexByUuid: [String: Int] = [:]
	var children: [Int: [Int]] = [:]

	init(_ entries: [TranscriptEntry]) {
		self.entries = entries
		for (index, entry) in entries.enumerated() {
			if let uuid = entry.envelope?.uuid { indexByUuid[uuid] = index }
		}
		for (index, entry) in entries.enumerated() {
			guard let parent = entry.chainParent.flatMap({ indexByUuid[$0] }) else { continue }
			children[parent, default: []].append(index)
		}
	}

	func anchor(lastPromptLeaf: String?) -> Int? {
		if let leaf = lastPromptLeaf.flatMap({ indexByUuid[$0] }) { return leaf }
		return entries.indices.last { entries[$0].envelope?.uuid != nil && entries[$0].envelope?.isMeta != true }
	}

	func latestDescendant(of start: Int) -> Int {
		var latest = start
		var stack = [start]
		var seen = Set<Int>()
		while let index = stack.popLast() {
			guard seen.insert(index).inserted else { continue }
			latest = Swift.max(latest, index)
			stack += children[index] ?? []
		}
		return latest
	}

	func path(to leaf: Int) -> Set<Int> {
		var path = Set<Int>()
		var current: Int? = leaf
		while let index = current, path.insert(index).inserted {
			current = entries[index].chainParent.flatMap { indexByUuid[$0] }
		}
		return path
	}
}
