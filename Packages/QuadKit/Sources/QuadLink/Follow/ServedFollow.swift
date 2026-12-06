import Foundation

/// A follow this node serves as a session's owner (`NodeLink+Serving.swift`), over the route its marker came by.
struct ServedFollow {
	struct Key: Hashable {
		var follower: String
		var session: String
	}

	/// Tells a replaced feed's late updates apart from the current one's.
	let generation: Int
	/// Served through iCloud (`NodeLink+CloudServing.swift`) rather than over the local network.
	let isCloud: Bool
	var expiresAt: Date
	/// The latest cursor the follower sent.
	var acknowledged: Int?
	/// The first line the feed sends and the line after the last one sent; nil until the first chunk goes out.
	var firstLine: Int?
	var sentThrough: Int?
	var feed: Task<Void, Never>?
	/// Through iCloud: the chunk records written and not yet deleted (record name → lines), and the live state record.
	var cloudChunks: [String: Range<Int>] = [:]
	var liveStateName: String?

	init(generation: Int, isCloud: Bool = false, expiresAt: Date, acknowledged: Int?) {
		self.generation = generation
		self.isCloud = isCloud
		self.expiresAt = expiresAt
		self.acknowledged = acknowledged
	}

	/// Whether a marker with `cursor` should restart the feed there.
	func needsRestart(at cursor: Int?) -> Bool {
		isCloud ? needsCloudRestart(at: cursor) : needsNearbyRestart(at: cursor)
	}

	/// Over Nearby: the follower holds more than was sent, or less than the feed started at (it held something else than
	/// the feed assumed), or it's behind what was sent and hasn't moved since its last marker (a chunk was lost). A cursor
	/// between the last one and what was sent is an ack.
	private func needsNearbyRestart(at cursor: Int?) -> Bool {
		guard let firstLine, let sentThrough else { return false }
		let held = cursor ?? -1
		return held > sentThrough || held < firstLine || (held < sentThrough && held <= (acknowledged ?? -1))
	}

	/// Through iCloud nothing is lost in transit, and a follower that hasn't fetched yet stays behind for a while: only a
	/// cursor past what was sent, or one no chunk record still covers (before the feed started, or deleted), restarts.
	private func needsCloudRestart(at cursor: Int?) -> Bool {
		guard let firstLine, let sentThrough else { return false }
		guard let cursor else { return !cloudChunks.values.contains { $0.lowerBound == firstLine } }
		if cursor == sentThrough { return false }
		return cursor > sentThrough || !cloudChunks.values.contains { $0.contains(cursor) }
	}
}
