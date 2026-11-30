import Foundation
import Observation

/// Tags, done and pinned state per session id. With a directory it loads `organizer.json` from it and
/// rewrites the file atomically after every change; without one it lives in memory only (demo, tests).
@MainActor @Observable public final class SessionMetadataStore {
	public static let fileName = "organizer.json"
	/// `~/Library/Application Support/QuadNode`.
	public static var defaultDirectory: URL { URL.applicationSupportDirectory.appending(path: "QuadNode") }

	public private(set) var entries: [String: SessionMetadata]
	/// The last load or save failure, for display; nil after a successful save.
	public internal(set) var lastError: String?
	public let fileURL: URL?

	/// Persistent: reads `directory/organizer.json` and writes it back on changes. A missing file starts empty;
	/// an unreadable one is moved aside to `organizer.json.unreadable` (not overwritten) and the store starts empty.
	public init(directory: URL) {
		let url = directory.appending(path: Self.fileName)
		fileURL = url
		do {
			entries = try Self.load(url)
		} catch {
			entries = [:]
			try? FileManager.default.moveItem(at: url, to: url.appendingPathExtension("unreadable"))
			lastError = "Couldn't read \(url.lastPathComponent): \(error.localizedDescription)"
		}
	}

	/// In memory only: nothing is read or written.
	public init(entries: [String: SessionMetadata] = [:]) {
		fileURL = nil
		self.entries = entries
	}

	/// The app's store in `defaultDirectory`.
	public static func standard() -> SessionMetadataStore { SessionMetadataStore(directory: defaultDirectory) }

	public func metadata(for id: String) -> SessionMetadata { entries[id] ?? SessionMetadata() }
	public func tags(for id: String) -> Set<String> { metadata(for: id).tags }

	/// Tags are trimmed; empty ones are dropped.
	public func setTags(_ tags: Set<String>, for id: String) {
		let cleaned = Set(tags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty })
		update(id) { $0.tags = cleaned }
	}

	/// Marks done (stamping `doneAt`) or not done again.
	public func toggleDone(_ id: String, now: Date = .now) {
		update(id) { metadata in
			metadata.isDone.toggle()
			metadata.doneAt = metadata.isDone ? now : nil
		}
	}

	public func togglePin(_ id: String) {
		update(id) { $0.isPinned.toggle() }
	}

	/// Every tag in use, most used first, then alphabetically.
	public var allTags: [String] {
		let counts = entries.values.flatMap(\.tags).reduce(into: [String: Int]()) { $0[$1, default: 0] += 1 }
		return counts.sorted { lhs, rhs in
			lhs.value != rhs.value ? lhs.value > rhs.value : lhs.key.localizedStandardCompare(rhs.key) == .orderedAscending
		}.map(\.key)
	}

	private func update(_ id: String, _ change: (inout SessionMetadata) -> Void) {
		var metadata = metadata(for: id)
		change(&metadata)
		entries[id] = metadata.isEmpty ? nil : metadata
		save()
	}
}
