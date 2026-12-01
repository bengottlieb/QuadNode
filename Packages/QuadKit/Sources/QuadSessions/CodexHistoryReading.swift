import QuadModels

/// Read-only history operations exposed by the local app server.
public protocol CodexHistoryReading: Sendable {
	func sessions() async throws -> [SessionSummary]
	func items(for rawID: String) async throws -> [TranscriptItem]
}
