import Foundation
import Testing
@testable import QuadModels

enum Fixtures {
	static func url(_ name: String) throws -> URL {
		let url = Bundle.module.url(forResource: name, withExtension: "jsonl", subdirectory: "Fixtures")
		return try #require(url)
	}

	static func lines(_ name: String) throws -> [Data] {
		JSONLines.lines(in: try Data(contentsOf: url(name)))
	}

	static func streamMessages(_ name: String) throws -> [StreamMessage] {
		try lines(name).map { try JSONLines.decode(StreamMessage.self, from: $0) }
	}

	static func transcript(_ name: String) throws -> [TranscriptEntry] {
		try lines(name).map { try JSONLines.decode(TranscriptEntry.self, from: $0) }
	}
}
