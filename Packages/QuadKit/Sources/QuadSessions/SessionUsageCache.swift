import Foundation
import QuadModels

/// Session usage, computed off the main actor and kept per transcript until its size or modification date changes
/// (a Codex session's until its `modified` changes), so selecting a session again is instant.
public actor SessionUsageCache {
	private struct Stamp: Hashable {
		let size: Int
		let modified: Date
	}

	private var transcripts: [URL: (stamp: Stamp, usage: SessionUsage)] = [:]
	private var codex: [String: (modified: Date, usage: SessionUsage?)] = [:]

	public init() {}

	/// The usage of a `claude` transcript; nil when it can't be read.
	public func usage(ofTranscript url: URL) async -> SessionUsage? {
		guard let stamp = Self.stamp(of: url) else { return nil }
		if let cached = transcripts[url], cached.stamp == stamp { return cached.usage }
		guard let usage = await Self.read(url) else { return nil }
		transcripts[url] = (stamp, usage)
		return usage
	}

	/// The usage of a Codex session from its history; nil when the history has no times.
	public func usage(ofCodex rawID: String, modified: Date, history: any CodexHistoryReading) async throws -> SessionUsage? {
		if let cached = codex[rawID], cached.modified == modified { return cached.usage }
		let entries = try await history.entries(for: rawID)
		let usage = await BlockingIO.run { SessionUsage(codexEntries: entries) }
		let result = usage.span == nil ? nil : usage
		codex[rawID] = (modified, result)
		return result
	}

	private static func stamp(of url: URL) -> Stamp? {
		guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false)),
			let size = (attributes[.size] as? NSNumber)?.intValue, let modified = attributes[.modificationDate] as? Date else { return nil }
		return Stamp(size: size, modified: modified)
	}

	private static func read(_ url: URL) async -> SessionUsage? {
		await BlockingIO.run {
			guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
			let entries = JSONLines.lines(in: data).compactMap { try? JSONLines.decode(TranscriptEntry.self, from: $0) }
			return SessionUsage(entries: entries)
		}
	}
}
