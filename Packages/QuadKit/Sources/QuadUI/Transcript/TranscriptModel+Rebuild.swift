import Foundation
import QuadModels

/// Live rebuilds (a tailed local transcript or a followed remote one). `Transcript` prunes dead branches, so each
/// rebuild folds every entry, not just the new ones. A rebuild waits for entries to pause, but never longer than
/// `rebuildMaxWait` after the first entry not on screen yet, so a steady stream (an agent mid-turn) can't hold the
/// view back. One rebuild runs at a time; entries that arrive during it get the next one.
extension TranscriptModel {
	static let rebuildQuiet = Duration.milliseconds(250)
	static let rebuildMaxWait = Duration.milliseconds(500)

	func scheduleRebuild(omitsEarlierHistory: Bool = false) {
		let now = ContinuousClock.now
		let first = unshownSince ?? now
		unshownSince = first
		rebuildDue = min(now + Self.rebuildQuiet, first + Self.rebuildMaxWait)
		rebuildOmitsEarlierHistory = omitsEarlierHistory
		guard rebuildTask == nil else { return }
		rebuildTask = Task {
			defer { rebuildTask = nil }
			while let due = rebuildDue {
				try await Task.sleep(until: due, clock: .continuous)
				guard rebuildDue == due else { continue }
				rebuildDue = nil
				unshownSince = nil
				fold = await TranscriptFold.build(sessionId: session.id, entries: entries, omitsEarlierHistory: rebuildOmitsEarlierHistory)
			}
		}
	}
}
