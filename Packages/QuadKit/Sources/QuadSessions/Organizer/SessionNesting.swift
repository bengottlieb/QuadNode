import Foundation

/// A listed session with how deep it sits under the sessions it was started from (0: top level).
public struct NestedSession: Sendable, Identifiable {
	public let session: SessionSummary
	public let depth: Int

	public var id: String { session.id }
}

/// Orders a list so each session started from another (`SessionSummary.parentID`) comes right after that session, one
/// level deeper, as the desktop app shows it. Otherwise keeps the given order: a session's children keep theirs among
/// themselves. A session whose parent isn't in the list (filtered out, another branch or section, not published) stays a
/// top-level row where it was; one in a parent cycle (or its own parent) is listed top level where the cycle is first met.
public enum SessionNesting {
	public static func rows(_ sessions: [SessionSummary], parent: (SessionSummary) -> String? = \.parentID) -> [NestedSession] {
		let ids = Set(sessions.map(\.id))
		var children: [String: [SessionSummary]] = [:]
		var listedParent: [String: String] = [:]
		for session in sessions {
			guard let id = parent(session), id != session.id, ids.contains(id) else { continue }
			listedParent[session.id] = id
			children[id, default: []].append(session)
		}
		var rows: [NestedSession] = []
		var visited: Set<String> = []
		func emit(_ session: SessionSummary, depth: Int) {
			guard visited.insert(session.id).inserted else { return }
			rows.append(NestedSession(session: session, depth: depth))
			for child in children[session.id] ?? [] { emit(child, depth: depth + 1) }
		}
		for session in sessions where !visited.contains(session.id) {
			if listedParent[session.id] == nil || !reachesTopLevel(from: session.id, listedParent: listedParent) {
				emit(session, depth: 0)
			}
		}
		return rows
	}

	/// Walks up the listed parents: true when they end at a top-level session, false when they loop.
	private static func reachesTopLevel(from id: String, listedParent: [String: String]) -> Bool {
		var seen: Set<String> = [id]
		var current = id
		while let next = listedParent[current] {
			guard seen.insert(next).inserted else { return false }
			current = next
		}
		return true
	}
}
