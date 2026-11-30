import Foundation
import QuadSessions

/// The stored-session list: loading, live refresh and search grouping.
extension Workspace {
	public func refresh() async {
		isLoading = true
		defer { isLoading = false }
		do {
			sessions = try await store.sessions()
			loadError = nil
		} catch {
			loadError = error.localizedDescription
		}
	}

	/// Refreshes the list whenever the store reports a change, until the calling task is cancelled.
	public func watchChanges() async {
		for await _ in store.changes() {
			await refresh()
		}
	}

	/// Sessions matching the search, grouped by working directory; groups ordered by their newest session.
	public var groups: [SessionGroup] {
		let query = searchText.trimmingCharacters(in: .whitespaces)
		let matching = query.isEmpty ? sessions : sessions.filter { $0.matches(query) }
		let byPath = Dictionary(grouping: matching) { $0.cwd ?? "" }
		return byPath.map { SessionGroup(path: $0.key, sessions: $0.value.sorted { $0.modified > $1.modified }) }
			.sorted { ($0.sessions.first?.modified ?? .distantPast) > ($1.sessions.first?.modified ?? .distantPast) }
	}
}

/// Sessions sharing one working directory.
public struct SessionGroup: Identifiable, Sendable {
	public let path: String
	public let sessions: [SessionSummary]

	public var id: String { path }
	public var name: String { path.isEmpty ? "Unknown folder" : URL(filePath: path).lastPathComponent }
}

extension SessionSummary {
	var displayTitle: String { title ?? lastPrompt ?? String(id.prefix(8)) }

	func matches(_ query: String) -> Bool {
		[title, lastPrompt, cwd, id].compactMap(\.self).contains { $0.localizedStandardContains(query) }
	}
}
