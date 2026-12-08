import Foundation
import QuadModels
import Testing
@testable import QuadSessions

/// Installing a moved transcript on the receiver: exclusive create, never overwriting, append onto an exact prefix only,
/// across volumes, and leftover cleanup.
struct MovedTranscriptWriterTests {
	@Test func createsExclusively() throws {
		let folder = try MoveTestFolder()
		defer { folder.remove() }
		let part = try folder.file("Moves/m.part", "a\nb\n")
		let target = folder.root.appending(path: "projects/-Users-me-App/s.jsonl")
		try MovedTranscriptWriter.install(part, at: target)
		#expect(folder.text(target) == "a\nb\n")
		#expect(!folder.exists(part))
	}

	@Test func neverOverwrites() throws {
		let folder = try MoveTestFolder()
		defer { folder.remove() }
		let part = try folder.file("Moves/m.part", "new\n")
		let target = try folder.file("projects/p/s.jsonl", "mine\n")
		#expect(throws: MovedTranscriptWriter.Failure.exists) { try MovedTranscriptWriter.install(part, at: target) }
		#expect(folder.text(target) == "mine\n")
		#expect(folder.exists(part))
	}

	@Test func appendsOntoAnExactPrefix() throws {
		let folder = try MoveTestFolder()
		defer { folder.remove() }
		let target = try folder.file("projects/p/s.jsonl", "a\n")
		let part = try folder.file("Moves/m.part", "b\nc\n")
		try MovedTranscriptWriter.append(part, onto: target, expecting: SessionMoveCopy(size: 2, sha256: MoveTestFolder.sha("a\n")))
		#expect(folder.text(target) == "a\nb\nc\n")
		#expect(!folder.exists(part))
	}

	@Test func refusesAMismatchedPrefix() throws {
		let folder = try MoveTestFolder()
		defer { folder.remove() }
		let target = try folder.file("projects/p/s.jsonl", "x\n")
		let part = try folder.file("Moves/m.part", "b\n")
		#expect(throws: MovedTranscriptWriter.Failure.changed) {
			try MovedTranscriptWriter.append(part, onto: target, expecting: SessionMoveCopy(size: 2, sha256: MoveTestFolder.sha("a\n")))
		}
		#expect(throws: MovedTranscriptWriter.Failure.changed) {
			try MovedTranscriptWriter.append(part, onto: target, expecting: SessionMoveCopy(size: 1, sha256: MoveTestFolder.sha("x")))
		}
		let missing = folder.root.appending(path: "projects/p/none.jsonl")
		#expect(throws: MovedTranscriptWriter.Failure.changed) {
			try MovedTranscriptWriter.append(part, onto: missing, expecting: SessionMoveCopy(size: 0, sha256: MoveTestFolder.sha("")))
		}
		#expect(folder.text(target) == "x\n")
		#expect(!folder.exists(missing))
		#expect(folder.exists(part))
	}

	@Test func copiesAcrossVolumesThenRenamesExclusively() throws {
		let folder = try MoveTestFolder()
		defer { folder.remove() }
		let part = try folder.file("Moves/m.part", "a\n")
		let target = folder.root.appending(path: "projects/p/s.jsonl")
		let crossVolume: MovedTranscriptWriter.ExclusiveRename = { from, to in
			from.pathExtension == "part" ? EXDEV : MovedTranscriptWriter.exclusiveRename(from, to)
		}
		try MovedTranscriptWriter.install(part, at: target, rename: crossVolume)
		#expect(folder.text(target) == "a\n")
		#expect(!folder.exists(part))
		#expect(!folder.exists(target.deletingLastPathComponent().appending(path: ".s.partial")))
		let second = try folder.file("Moves/n.part", "b\n")
		#expect(throws: MovedTranscriptWriter.Failure.exists) { try MovedTranscriptWriter.install(second, at: target, rename: crossVolume) }
		#expect(folder.text(target) == "a\n")
		#expect(!folder.exists(target.deletingLastPathComponent().appending(path: ".s.partial")))
	}

	@Test func removesOnlyLeftoverParts() throws {
		let folder = try MoveTestFolder()
		defer { folder.remove() }
		let part = try folder.file("Moves/a.part", "x")
		let other = try folder.file("Moves/notes.txt", "y")
		MovedTranscriptWriter.removeLeftovers(in: MovedTranscriptWriter.movesDirectory(in: folder.root))
		#expect(!folder.exists(part))
		#expect(folder.exists(other))
	}
}
