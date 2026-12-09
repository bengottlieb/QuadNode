import Foundation
import QuadModels
import QuadSessions

/// What the inspector's usage depends on: the session, its last activity, and the phase, so a hosted session's usage
/// is read again as each turn finishes.
struct SessionUsageKey: Hashable {
	let sessionID: String
	let modified: Date
	let phase: SessionPhase?
}

/// A session's usage as the inspector last loaded it.
struct LoadedUsage {
	let sessionID: String
	let usage: SessionUsage?
}

/// The selected session's usage for the inspector's Usage section (`StatusInspectorSections+Usage`).
extension Workspace {
	/// This Mac's stored session the inspector shows usage for: the selected one, or the one the selected hosted
	/// session continues; nil for a remote session.
	var usageSession: SessionSummary? {
		if let hosted = selectedHostedSession {
			return hosted.sessionId.flatMap { id in allSessions.first { $0.provider == .claude && $0.id == id && $0.fileURL != nil } }
		}
		guard let session = selectedSession, session.remote == nil else { return nil }
		return session
	}

	var usageKey: SessionUsageKey? {
		guard let session = usageSession else { return nil }
		return SessionUsageKey(sessionID: session.id, modified: session.modified, phase: selectedHostedSession.map { status(for: $0).phase })
	}

	/// The session's usage, from the cache when its transcript hasn't changed; nil when there's nothing to show.
	func usage(of session: SessionSummary) async -> SessionUsage? {
		let usage: SessionUsage?
		switch session.provider {
		case .claude:
			guard let file = session.fileURL else { return nil }
			usage = await usageCache.usage(ofTranscript: file)
		case .codex:
			guard let codexHistory else { return nil }
			usage = try? await usageCache.usage(ofCodex: session.rawID, modified: session.modified, history: codexHistory)
		case .remote:
			return nil
		}
		guard let usage, !usage.isEmpty else { return nil }
		return usage
	}
}
