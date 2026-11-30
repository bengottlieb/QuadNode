import Foundation
import Testing
import QuadModels
@testable import QuadGuardCore

/// SessionEnd runs after a blocked process wrote its notice and exit checkpoint (seen live on 2.1.332):
/// the guard repairs the dead end there, so the next plain resume loads the newer turns unblocked.
struct SessionEndRepairTests {
	typealias Rows = StaleBranchTests

	func lineCount(_ fixture: GuardFixture) throws -> Int {
		try String(contentsOf: fixture.transcript, encoding: .utf8).split(separator: "\n").count
	}

	@Test func sessionEndRepairsAndTheNextResumeIsNotBlocked() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		try fixture.append(StaleBranchRepairTests.deadEnd)
		let before = try Data(contentsOf: fixture.transcript)
		let engine = fixture.engine()
		#expect(engine.handle(.sessionEnd, input: fixture.input(), pid: 200) == .allow)
		let repaired = try Data(contentsOf: fixture.transcript)
		#expect(repaired.prefix(before.count) == before)
		#expect(String(decoding: repaired.dropFirst(before.count), as: UTF8.self) == StaleBranchRepairTests.expectedLine)
		// Idempotent with itself and with SessionStart: no second line, and no block.
		_ = engine.handle(.sessionEnd, input: fixture.input(), pid: 200)
		_ = engine.handle(.sessionStart, input: fixture.input(source: "resume"), pid: 100)
		#expect(try Data(contentsOf: fixture.transcript) == repaired)
		#expect(engine.handle(.prompt, input: fixture.input(prompt: "hi"), pid: 100) == .allow)
	}

	@Test func sessionStartThenSessionEndAppendsOnce() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		try fixture.append(StaleBranchRepairTests.deadEnd)
		let count = try lineCount(fixture)
		_ = fixture.engine().handle(.sessionStart, input: fixture.input(source: "resume"), pid: 100)
		_ = fixture.engine().handle(.sessionEnd, input: fixture.input(), pid: 100)
		#expect(try lineCount(fixture) == count + 1)
	}

	@Test func healthyTranscriptIsUntouchedOnSessionEnd() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		try fixture.append(Rows.session + Rows.turnA)
		let before = try Data(contentsOf: fixture.transcript)
		_ = fixture.engine().handle(.sessionEnd, input: fixture.input(), pid: 100)
		#expect(try Data(contentsOf: fixture.transcript) == before)
	}

	@Test func commandRepairsWithoutAnOwner() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		try fixture.append(StaleBranchRepairTests.deadEnd)
		let count = try lineCount(fixture)
		let locator = OwnerLocator(sessionsDirectory: fixture.directory.appending(path: "sessions"), parentOf: { _ in nil })
		let input = #"{"session_id":"\#(GuardFixture.session)","transcript_path":"\#(fixture.path)","hook_event_name":"SessionEnd","reason":"other"}"#
		#expect(GuardCommand.run(arguments: ["g", "session-end"], input: Data(input.utf8), environment: [:], store: fixture.store, locator: locator) == nil)
		#expect(try lineCount(fixture) == count + 1)
	}
}
