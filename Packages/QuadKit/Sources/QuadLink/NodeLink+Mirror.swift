import Foundation
import QuadSessions

/// Operations on the mirror of followed transcripts, one at a time and off the main actor.
extension NodeLink {
	/// Runs `work` on the mirror off the main actor after every earlier mirror operation, then `then` with its result.
	func withMirror<Result: Sendable>(_ work: @escaping @Sendable (TranscriptMirror) -> Result, then: @escaping @MainActor (Result) -> Void) {
		guard let mirror else { return }
		let previous = mirrorQueue
		mirrorQueue = Task {
			await previous?.value
			then(await BlockingIO.run { work(mirror) })
		}
	}

	/// Deletes mirrors not touched within `TranscriptMirror.retention`.
	func pruneMirror() {
		withMirror { $0.prune() } then: { _ in }
	}
}
