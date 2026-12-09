import QuadModels

/// Read-only history operations exposed by the local app server.
public protocol CodexHistoryReading: Sendable {
	func sessions() async throws -> [SessionSummary]
	func items(for rawID: String) async throws -> [TranscriptItem]
	/// The session's history entries in order, each in `CodexTranscriptLine`'s shape.
	func entries(for rawID: String) async throws -> [JSONValue]
}

public extension CodexHistoryReading {
	func items(for rawID: String) async throws -> [TranscriptItem] {
		CodexTranscriptLine.items(fromEntries: try await entries(for: rawID))
	}
}
