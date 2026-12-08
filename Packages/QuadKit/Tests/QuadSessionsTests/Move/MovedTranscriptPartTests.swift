import Foundation
import Testing
@testable import QuadSessions

/// The receiver's temporary file and the owner's snapshot.
struct MovedTranscriptPartTests {
	@Test func hashesTheExistingCopyThenTheNewBytes() async throws {
		let folder = try MoveTestFolder()
		defer { folder.remove() }
		let existing = try folder.file("projects/p/s.jsonl", "a\nleft over")
		let url = folder.root.appending(path: "Moves/m.part")
		let part = try MovedTranscriptPart(at: url, existing: existing, existingSize: 2)
		try await part.append(Data("b\n".utf8))
		try await part.append(Data("c\n".utf8))
		#expect(try await part.finish() == MoveTestFolder.sha("a\nb\nc\n"))
		#expect(try await part.finish() == MoveTestFolder.sha("a\nb\nc\n"))
		#expect(folder.text(url) == "b\nc\n")
		#expect(throws: (any Error).self) { try MovedTranscriptPart(at: url) }
		await part.discard()
		#expect(!folder.exists(url))
		#expect(throws: MovedTranscriptWriter.Failure.changed) { try MovedTranscriptPart(at: url, existing: existing, existingSize: 99) }
	}

	@Test func snapshotEndsAtTheLastNewline() throws {
		let folder = try MoveTestFolder()
		defer { folder.remove() }
		let url = try folder.file("s.jsonl", "a\nbb\npartial")
		let snapshot = try TranscriptSnapshot(of: url)
		#expect(snapshot.size == 5)
		#expect(snapshot.sha256 == MoveTestFolder.sha("a\nbb\n"))
		#expect(try snapshot.read(at: 2, count: 100) == Data("bb\n".utf8))
		#expect(try snapshot.sha256(ofFirst: 2) == MoveTestFolder.sha("a\n"))
		#expect(try snapshot.sha256(ofFirst: 6) == nil)
		#expect(snapshot.hasChanged())
	}

	@Test func snapshotNoticesGrowth() throws {
		let folder = try MoveTestFolder()
		defer { folder.remove() }
		let url = try folder.file("s.jsonl", "a\n")
		let snapshot = try TranscriptSnapshot(of: url)
		#expect(!snapshot.hasChanged())
		let handle = try FileHandle(forWritingTo: url)
		try handle.seekToEnd()
		try handle.write(contentsOf: Data("b\n".utf8))
		try handle.close()
		#expect(snapshot.hasChanged())
	}
}
