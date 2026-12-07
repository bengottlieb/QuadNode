import Foundation

/// Open Quickly's project matching, Xcode-style: the query's characters must appear in the project's display name in
/// order (case- and diacritic-insensitive). Exact names rank first, then prefixes, contiguous substrings, and scattered
/// subsequences; ties go to the project with the newest session.
public enum ProjectQuickMatch {
	/// A project Open Quickly can offer: its key, its newest session's date and its session count.
	public struct Candidate: Sendable, Hashable, Identifiable {
		public let key: ProjectKey
		public let newest: Date
		public let count: Int

		public var id: String { key.id }

		public init(key: ProjectKey, newest: Date, count: Int) {
			self.key = key
			self.newest = newest
			self.count = count
		}
	}

	enum Rank: Int, Comparable {
		case exact, prefix, substring, scattered

		static func < (lhs: Rank, rhs: Rank) -> Bool { lhs.rawValue < rhs.rawValue }
	}

	/// The candidates matching `query`, best first; an empty query lists every candidate, newest first.
	public static func matches(_ query: String, in candidates: [Candidate]) -> [Candidate] {
		let needle = folded(query.trimmingCharacters(in: .whitespacesAndNewlines))
		return candidates
			.compactMap { candidate in rank(of: needle, in: folded(candidate.key.displayName)).map { (candidate, $0) } }
			.sorted { lhs, rhs in
				if lhs.1 != rhs.1 { return lhs.1 < rhs.1 }
				if lhs.0.newest != rhs.0.newest { return lhs.0.newest > rhs.0.newest }
				return lhs.0.key.displayName.localizedStandardCompare(rhs.0.key.displayName) == .orderedAscending
			}
			.map(\.0)
	}

	static func rank(of needle: String, in name: String) -> Rank? {
		if needle.isEmpty || needle == name { return .exact }
		if name.hasPrefix(needle) { return .prefix }
		if name.contains(needle) { return .substring }
		var remaining = needle[...]
		for character in name where character == remaining.first {
			remaining.removeFirst()
			if remaining.isEmpty { return .scattered }
		}
		return nil
	}

	private static func folded(_ text: String) -> String {
		text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
	}
}
