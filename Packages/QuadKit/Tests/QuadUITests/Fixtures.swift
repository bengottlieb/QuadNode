import Foundation
import Testing
import QuadModels

enum Fixtures {
	static func lines(_ name: String) throws -> [Data] {
		let url = try #require(Bundle.module.url(forResource: name, withExtension: "jsonl", subdirectory: "Fixtures"))
		return JSONLines.lines(in: try Data(contentsOf: url))
	}

	static func streamMessages(_ name: String) throws -> [StreamMessage] {
		try lines(name).map { try JSONLines.decode(StreamMessage.self, from: $0) }
	}

	static func transcript(_ name: String) throws -> [TranscriptEntry] {
		try lines(name).map { try JSONLines.decode(TranscriptEntry.self, from: $0) }
	}
}
