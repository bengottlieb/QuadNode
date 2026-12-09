import Foundation
import Observation
import QuadModels

/// Tags, done, pinned and hidden state and the transcript view per session id. With a directory it loads `organizer.json` from it and
/// rewrites the file atomically after every change; without one it lives in memory only (demo, tests).
@MainActor @Observable public final class SessionMetadataStore {
	public static let fileName = "organizer.json"
	/// `~/Library/Application Support/QuadNode`.
	public static var defaultDirectory: URL { URL.applicationSupportDirectory.appending(path: "QuadNode") }

	public internal(set) var entries: [String: SessionMetadata]
	/// The last load or save failure, for display; nil after a successful save.
	public internal(set) var lastError: String?
	public let fileURL: URL?
	/// The file has been read (always true in memory); nothing is saved before, so the file isn't clobbered.
	public internal(set) var isLoaded: Bool
	/// The format version of the file as read (nil: no file, or already rewritten in the current format).
	var fileVersion: Int?

	/// Persistent: reads `directory/organizer.json` now and writes it back on changes. A missing file starts empty;
	/// an unreadable one is moved aside to `organizer.json.unreadable` (not overwritten) and the store starts empty.
	public init(directory: URL) {
		fileURL = directory.appending(path: Self.fileName)
		entries = [:]
		isLoaded = false
		finishLoading(Self.read(directory.appending(path: Self.fileName)))
	}

	/// Persistent like `init(directory:)`, but empty until `load()` reads the file (off the main actor).
	public init(deferredDirectory directory: URL) {
		fileURL = directory.appending(path: Self.fileName)
		entries = [:]
		isLoaded = false
	}

	/// In memory only: nothing is read or written.
	public init(entries: [String: SessionMetadata] = [:]) {
		fileURL = nil
		self.entries = entries
		isLoaded = true
	}

	/// The app's store in `defaultDirectory`, read by the first `load()`.
	public static func standard() -> SessionMetadataStore { SessionMetadataStore(deferredDirectory: defaultDirectory) }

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

	public func toggleHidden(_ id: String) {
		update(id) { $0.isHidden.toggle() }
	}

	/// Forgets everything about the session (after it was deleted).
	public func remove(_ id: String) {
		guard entries.removeValue(forKey: id) != nil else { return }
		save()
	}

	/// nil goes back to the default transcript view.
	public func setTranscriptMode(_ mode: TranscriptMode?, for id: String) {
		update(id) { $0.transcriptMode = mode }
	}

	/// Records that the session was moved here (nil forgets it).
	public func setMovedIn(_ movedIn: SessionMetadata.MovedIn?, for id: String) {
		update(id) { $0.movedIn = movedIn }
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
