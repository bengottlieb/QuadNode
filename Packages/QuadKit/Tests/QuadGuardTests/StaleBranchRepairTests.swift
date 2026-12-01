import Foundation
import Testing
import QuadModels
@testable import QuadGuardCore

/// The corrective checkpoint: one appended line on a dead end, nothing at all otherwise.
struct StaleBranchRepairTests {
	typealias Rows = StaleBranchTests
	static let deadEnd = Rows.session + Rows.turnA + [Rows.notice("n1", parent: "s1"), Rows.notice("n2", parent: "n1"), Rows.checkpoint("n2")]
	static let expectedLine = #"{"type":"last-prompt","leafUuid":"s2","sessionId":"\#(GuardFixture.session)"}"# + "\n"

	func repair(_ fixture: GuardFixture) -> StaleBranchRepair.Outcome {
		StaleBranchRepair.repairIfNeeded(path: fixture.path, sessionId: GuardFixture.session)
	}

	@Test func deadEndGetsExactlyOneCheckpointOnTheNewestTurn() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		try fixture.append(Self.deadEnd)
		let before = try Data(contentsOf: fixture.transcript)
		#expect(repair(fixture) == .repaired(leafUuid: "s2"))
		let after = try Data(contentsOf: fixture.transcript)
		#expect(after.prefix(before.count) == before)
		#expect(String(decoding: after.dropFirst(before.count), as: UTF8.self) == Self.expectedLine)
		let entries = try after.split(separator: 10).map { try JSONLines.decode(TranscriptEntry.self, from: Data($0)) }
		#expect(Transcript.activePath(entries).compactMap(\.envelope?.uuid) == ["u1", "a1", "s1", "u2", "a2", "s2"])
		// Repaired: a second check finds nothing to do.
		#expect(repair(fixture) == .notNeeded)
		#expect(try Data(contentsOf: fixture.transcript) == after)
	}

	static let healthy: [[String]] = [
		Rows.session + Rows.turnA,
		Rows.session + Rows.turnA + [Rows.notice("n1", parent: "s1"), Rows.checkpoint("s2")],
		Rows.session + [Rows.notice("n1", parent: "s1"), Rows.checkpoint("n1")],
		Rows.session + [Rows.notice("n1", parent: "s1")] + Rows.turnA,
	]

	@Test(arguments: healthy) func healthyTranscriptIsUntouched(lines: [String]) throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		try fixture.append(lines)
		let before = try Data(contentsOf: fixture.transcript)
		#expect(repair(fixture) == .notNeeded)
		#expect(try Data(contentsOf: fixture.transcript) == before)
	}

	@Test func missingNewlineIsAddedBeforeTheLine() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		let before = Data(Self.deadEnd.joined(separator: "\n").utf8)
		try before.write(to: fixture.transcript)
		#expect(repair(fixture) == .repaired(leafUuid: "s2"))
		let after = try Data(contentsOf: fixture.transcript)
		#expect(after.prefix(before.count) == before)
		#expect(String(decoding: after.dropFirst(before.count), as: UTF8.self) == "\n" + Self.expectedLine)
	}

	@Test func missingFileIsNotCreated() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		#expect(repair(fixture) == .notNeeded)
		#expect(!FileManager.default.fileExists(atPath: fixture.path))
	}

	@Test(arguments: [false, true]) func obsoleteSnapshotNeverAppends(replaced: Bool) throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		try fixture.append(Self.deadEnd)
		let file = try #require(try RepairFile(path: fixture.path))
		#expect(try StaleBranch.newerLeaf(tail: file.lines(limit: StaleBranchRepair.scanLimit)) == "s2")
		let original = try Data(contentsOf: fixture.transcript)
		let moved = fixture.directory.appending(path: "original.jsonl")
		if replaced {
			try FileManager.default.moveItem(at: fixture.transcript, to: moved)
			try original.write(to: fixture.transcript)
		} else {
			try fixture.append([Rows.checkpoint("s2")])
		}
		let before = try Data(contentsOf: fixture.transcript)
		#expect(try StaleBranchRepair.repair(file, sessionId: GuardFixture.session, scanLimit: StaleBranchRepair.scanLimit) == .failed)
		#expect(try Data(contentsOf: fixture.transcript) == before)
		if replaced { #expect(try Data(contentsOf: moved) == original) }
	}

	@Test func concurrentRepairsAppendExactlyOnce() async throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		try fixture.append(Self.deadEnd)
		let outcomes = await withTaskGroup(of: StaleBranchRepair.Outcome.self) { group in
			for _ in 0..<8 { group.addTask { repair(fixture) } }
			return await group.reduce(into: []) { $0.append($1) }
		} as [StaleBranchRepair.Outcome]
		#expect(outcomes.filter { $0 == .repaired(leafUuid: "s2") }.count == 1)
		#expect(outcomes.filter { $0 == .notNeeded }.count == 7)
	}
}
