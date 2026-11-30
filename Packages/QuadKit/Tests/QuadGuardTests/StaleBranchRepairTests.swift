import Foundation
import Testing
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

	@Test func appendFailsOnAMissingFile() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		#expect(!StaleBranchRepair.append(Data("x".utf8), to: fixture.path))
		#expect(!FileManager.default.fileExists(atPath: fixture.path))
	}
}
