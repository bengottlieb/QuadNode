import Foundation
import Observation
import QuadModels
import QuadSessions

/// A stored session shown from its transcript. When another process owns the session,
/// new entries are tailed and the view rebuilt (read-only live view).
@MainActor @Observable public final class TranscriptModel {
	public let session: SessionSummary
	public private(set) var fold = TranscriptFold()
	public private(set) var isLoading = true
	public private(set) var error: String?
	@ObservationIgnored private let store: any SessionStore
	@ObservationIgnored private let codexHistory: (any CodexHistoryReading)?
	@ObservationIgnored private var entries: [TranscriptEntry] = []
	@ObservationIgnored private var seen: Set<String> = []
	@ObservationIgnored private var rebuildTask: Task<Void, any Error>?

	public init(session: SessionSummary, store: any SessionStore, codexHistory: (any CodexHistoryReading)? = nil) {
		self.session = session
		self.store = store
		self.codexHistory = codexHistory
	}

	/// Loads the transcript, then (for live sessions) tails it until the calling task is cancelled.
	/// The tail starts before the initial read so nothing appended in between is missed;
	/// duplicates are dropped by entry uuid.
	public func load() async {
		error = nil
		isLoading = true
		do {
			switch session.provider {
			case .claude: break
			case .codex:
				guard let codexHistory else { throw SessionStoreError.notImplemented }
				let items = try await codexHistory.items(for: session.rawID)
				fold = await TranscriptFold.build(history: items)
				isLoading = false
				return
			case .remote:
				// Transcripts aren't transferred: another Mac's stays there.
				throw SessionStoreError.notImplemented
			}
			let tail = session.owner != nil ? store.tail(session) : nil
			add(try await store.entries(for: session))
			fold = await TranscriptFold.build(sessionId: session.id, entries: entries)
			isLoading = false
			guard let tail else { return }
			try await follow(tail)
		} catch is CancellationError {
			return
		} catch {
			isLoading = false
			self.error = error.localizedDescription
		}
	}

	/// Rebuilds shortly after entries stop arriving (`Transcript` prunes dead branches,
	/// so it needs every entry, not just the new ones).
	private func follow(_ tail: AsyncThrowingStream<TranscriptEntry, any Error>) async throws {
		for try await entry in tail where add([entry]) {
			rebuildTask?.cancel()
			rebuildTask = Task {
				try await Task.sleep(for: .milliseconds(250))
				fold = await TranscriptFold.build(sessionId: session.id, entries: entries)
			}
		}
	}

	/// Appends entries not seen yet; returns whether any were new.
	@discardableResult private func add(_ new: [TranscriptEntry]) -> Bool {
		let fresh = new.filter { entry in
			guard let uuid = entry.envelope?.uuid else { return true }
			return seen.insert(uuid).inserted
		}
		entries += fresh
		return !fresh.isEmpty
	}
}
