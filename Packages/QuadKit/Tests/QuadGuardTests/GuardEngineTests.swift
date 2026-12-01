import Foundation
import Testing
import QuadModels
@testable import QuadGuardCore

/// One process (pid 100) loads the session, then something gets appended, then it submits a prompt.
struct GuardEngineTests {
	let blocked = GuardDecision.block(reason: SessionGuard.blockReason)

	@Test func noForeignWriteAllows() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		try fixture.append([GuardFixture.prompt("one", promptId: "p0"), GuardFixture.reply("1")])
		let engine = fixture.engine()
		#expect(engine.handle(.sessionStart, input: fixture.input(source: "resume"), pid: 100) == .allow)
		#expect(engine.handle(.prompt, input: fixture.input(), pid: 100) == .allow)
	}

	@Test func foreignPromptAndReplyBlock() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		try fixture.append([GuardFixture.prompt("one", promptId: "p0")])
		let engine = fixture.engine()
		_ = engine.handle(.sessionStart, input: fixture.input(source: "resume"), pid: 100)
		try fixture.append([GuardFixture.prompt("elsewhere", promptId: "p-other"), GuardFixture.reply("sure")])
		#expect(engine.handle(.prompt, input: fixture.input(), pid: 100) == blocked)
	}

	@Test func replyFromAnotherKindOfClientBlocks() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		let engine = fixture.engine(entrypoint: "cli")
		_ = engine.handle(.sessionStart, input: fixture.input(source: "startup"), pid: 100)
		// The other app's prompt landed before this process's record; only its reply comes after.
		try fixture.append([GuardFixture.reply("late", entrypoint: "claude-desktop")])
		#expect(engine.handle(.prompt, input: fixture.input(), pid: 100) == blocked)
	}

	@Test func onlyMetadataAllows() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		try fixture.append([GuardFixture.prompt("one", promptId: "p0"), GuardFixture.reply("1")])
		let engine = fixture.engine()
		_ = engine.handle(.sessionStart, input: fixture.input(source: "resume"), pid: 100)
		try fixture.append(GuardFixture.metadata)
		#expect(engine.handle(.prompt, input: fixture.input(), pid: 100) == .allow)
	}

	@Test func ownTurnWithoutStopAllows() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		let engine = fixture.engine()
		_ = engine.handle(.sessionStart, input: fixture.input(source: "startup"), pid: 100)
		#expect(engine.handle(.prompt, input: fixture.input(promptId: "p1"), pid: 100) == .allow)
		// Interrupted: the turn's entries are written but no Stop hook runs.
		try fixture.append([GuardFixture.prompt("hello", promptId: "p1"), GuardFixture.reply("partial"), GuardFixture.toolResult(promptId: "p1")])
		#expect(engine.handle(.prompt, input: fixture.input(promptId: "p2"), pid: 100) == .allow)
	}

	@Test func stopRemembersForeignTurnsUntilResend() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		var engine = fixture.engine()
		engine.scanLimit = 1024
		_ = engine.handle(.sessionStart, input: fixture.input(source: "startup"), pid: 100)
		try fixture.append([GuardFixture.prompt("elsewhere", promptId: "p-other")])
		_ = engine.handle(.stop, input: fixture.input(), pid: 100)
		try fixture.append([String(repeating: " ", count: 2048)])
		_ = engine.handle(.stop, input: fixture.input(), pid: 100)
		#expect(engine.handle(.prompt, input: fixture.input(), pid: 100) == blocked)
		_ = engine.handle(.stop, input: fixture.input(), pid: 100)
		#expect(engine.handle(.prompt, input: fixture.input(), pid: 100) == .allow)
		#expect(engine.handle(.prompt, input: fixture.input(prompt: "next"), pid: 100) == .allow)
	}

	@Test func stopPreservesAnEarlierRefusalEvenOutsideTheTail() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		var engine = fixture.engine()
		engine.scanLimit = 1024
		_ = engine.handle(.sessionStart, input: fixture.input(source: "startup"), pid: 100)
		try fixture.append([GuardFixture.prompt("elsewhere", promptId: "p-other")])
		#expect(engine.handle(.prompt, input: fixture.input(), pid: 100) == blocked)
		try fixture.append([String(repeating: " ", count: 2048)])
		_ = engine.handle(.stop, input: fixture.input(), pid: 100)
		#expect(engine.handle(.prompt, input: fixture.input(prompt: "different prompt"), pid: 100) == blocked)
		_ = engine.handle(.sessionStart, input: fixture.input(source: "resume"), pid: 100)
		#expect(engine.handle(.prompt, input: fixture.input(prompt: "after reload"), pid: 100) == .allow)
	}

	@Test func missingStateAllowsAndRecords() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		try fixture.append([GuardFixture.prompt("elsewhere", promptId: "p-other")])
		let engine = fixture.engine()
		#expect(engine.handle(.prompt, input: fixture.input(), pid: 100) == .allow)
		let record = try #require(fixture.store.load(sessionId: GuardFixture.session, pid: 100))
		#expect(record.ownPromptIds == ["p-own"])
		try fixture.append([GuardFixture.prompt("again", promptId: "p-other-2")])
		#expect(engine.handle(.prompt, input: fixture.input(promptId: "p3"), pid: 100) == blocked)
	}

	@Test func anotherProcessHasItsOwnRecord() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		let engine = fixture.engine()
		_ = engine.handle(.sessionStart, input: fixture.input(source: "resume"), pid: 100)
		_ = engine.handle(.sessionStart, input: fixture.input(source: "resume"), pid: 200)
		#expect(engine.handle(.prompt, input: fixture.input(promptId: "a1"), pid: 100) == .allow)
		try fixture.append([GuardFixture.prompt("from a", promptId: "a1"), GuardFixture.reply("ok")])
		_ = engine.handle(.stop, input: fixture.input(), pid: 100)
		#expect(engine.handle(.prompt, input: fixture.input(promptId: "b1"), pid: 200) == blocked)
		#expect(engine.handle(.prompt, input: fixture.input(promptId: "a2"), pid: 100) == .allow)
	}
}
