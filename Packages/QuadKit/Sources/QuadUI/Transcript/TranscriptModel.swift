import Foundation
import Observation
import QuadLink
import QuadModels
import QuadSessions

/// A stored session shown from its transcript. A local Claude session's transcript is tailed while it's shown, owner or
/// not, so a process that opens it later is picked up: new entries rebuild the view. A session on another node is shown from this
/// node's mirror of it, followed while it's loaded (`TranscriptModel+Remote.swift`).
@MainActor @Observable public final class TranscriptModel {
	public let session: SessionSummary
	public internal(set) var fold = TranscriptFold()
	public internal(set) var isLoading = true
	public private(set) var error: String?
	/// A remote session's follow, as the link reports it; nil for local sessions.
	public internal(set) var followState: FollowedTranscript?
	@ObservationIgnored private let store: any SessionStore
	@ObservationIgnored private let codexHistory: (any CodexHistoryReading)?
	@ObservationIgnored let nodeLink: NodeLink?
	@ObservationIgnored var entries: [TranscriptEntry] = []
	/// A followed Codex session's raw lines (`TranscriptModel+RemoteCodex.swift`).
	@ObservationIgnored var codexLines: [Data] = []
	@ObservationIgnored private var seen: Set<String> = []
	@ObservationIgnored var rebuildTask: Task<Void, any Error>?
	/// When the first entry not on screen yet arrived, when the next rebuild is due, and its notice (`+Rebuild`).
	@ObservationIgnored var unshownSince: ContinuousClock.Instant?
	@ObservationIgnored var rebuildDue: ContinuousClock.Instant?
	@ObservationIgnored var rebuildOmitsEarlierHistory = false

	public init(session: SessionSummary, store: any SessionStore, codexHistory: (any CodexHistoryReading)? = nil, nodeLink: NodeLink? = nil) {
		self.session = session
		self.store = store
		self.codexHistory = codexHistory
		self.nodeLink = nodeLink
	}

	/// Loads the transcript, then (for a local Claude session) tails it until the calling task is cancelled.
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
				try await followRemote()
				return
			}
			let tail = store.tail(session)
			add(try await store.entries(for: session))
			fold = await TranscriptFold.build(sessionId: session.id, entries: entries)
			isLoading = false
			try await follow(tail)
		} catch is CancellationError {
			return
		} catch {
			isLoading = false
			self.error = error.localizedDescription
		}
	}

	/// Rebuilds as entries arrive (`TranscriptModel+Rebuild.swift`).
	private func follow(_ tail: AsyncThrowingStream<TranscriptEntry, any Error>) async throws {
		for try await entry in tail where add([entry]) {
			scheduleRebuild()
		}
	}

	/// Appends entries not seen yet; returns whether any were new.
	@discardableResult func add(_ new: [TranscriptEntry]) -> Bool {
		let fresh = new.filter { entry in
			guard let uuid = entry.envelope?.uuid else { return true }
			return seen.insert(uuid).inserted
		}
		entries += fresh
		return !fresh.isEmpty
	}
}
