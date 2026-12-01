import Foundation
import QuadModels

/// Per-session transcript views, kept in the organizer metadata.
extension Workspace {
	/// The session's own view; nil follows the default.
	public func transcriptMode(for sessionId: String) -> TranscriptMode? {
		metadata.metadata(for: sessionId).transcriptMode
	}

	public func setTranscriptMode(_ mode: TranscriptMode?, for sessionId: String) {
		metadata.setTranscriptMode(mode, for: sessionId)
	}
}
