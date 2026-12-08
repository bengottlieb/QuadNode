import Foundation
import QuadModels

/// The store of a node with no sessions of its own (the iOS remote client): it lists nothing, so the workspace shows
/// only the sessions of the user's Macs, which come through `NodeLink`, never through a store.
public struct RemoteOnlySessionStore: SessionStore {
	public init() {}

	public func sessions() async throws -> [SessionSummary] { [] }

	/// Never called: there are no local sessions to read.
	public func entries(for session: SessionSummary) async throws -> [TranscriptEntry] { [] }

	/// Finishes at once: there are no local transcripts to tail.
	public func tail(_ session: SessionSummary) -> AsyncThrowingStream<TranscriptEntry, any Error> {
		AsyncThrowingStream { $0.finish() }
	}

	public func liveSessions() async throws -> [LiveSessionRecord] { [] }
}
