import Foundation
import Testing
import QuadModels
@testable import QuadGuardCore

/// Escape hatch, fail-open cases, cleanup, owner lookup and the command's output.
struct GuardEdgeTests {
	let blocked = GuardDecision.block(reason: ConversationGuard.blockReason)

	@Test func sameMessageAgainGoesThroughWithinTheWindow() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		let engine = fixture.engine()
		let start = Date(timeIntervalSince1970: 1_000_000)
		_ = engine.handle(.sessionStart, input: fixture.input(source: "resume"), pid: 100, now: start)
		try fixture.append([GuardFixture.prompt("elsewhere", promptId: "p-other")])
		#expect(engine.handle(.prompt, input: fixture.input(prompt: "mine", promptId: "1"), pid: 100, now: start) == blocked)
		#expect(engine.handle(.prompt, input: fixture.input(prompt: "different", promptId: "2"), pid: 100, now: start + 5) == blocked)
		#expect(engine.handle(.prompt, input: fixture.input(prompt: "different", promptId: "3"), pid: 100, now: start + 10) == .allow)
		// Allowed means seen: the next prompt goes through too.
		#expect(engine.handle(.prompt, input: fixture.input(prompt: "next", promptId: "4"), pid: 100, now: start + 20) == .allow)
	}

	@Test func sameMessageAfterTheWindowIsBlockedAgain() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		let engine = fixture.engine()
		let start = Date(timeIntervalSince1970: 1_000_000)
		_ = engine.handle(.sessionStart, input: fixture.input(source: "resume"), pid: 100, now: start)
		try fixture.append([GuardFixture.prompt("elsewhere", promptId: "p-other")])
		#expect(engine.handle(.prompt, input: fixture.input(prompt: "mine"), pid: 100, now: start) == blocked)
		#expect(engine.handle(.prompt, input: fixture.input(prompt: "mine"), pid: 100, now: start + 121) == blocked)
	}

	@Test func malformedInputAllows() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		let locator = OwnerLocator(sessionsDirectory: fixture.directory) { $0 == 100 ? 1 : 100 }
		let environment = ["CLAUDE_PID": "100"]
		for input in ["", "not json", "[1,2]", #"{"session_id":42}"#, #"{"session_id":"../../etc","transcript_path":"/x"}"#] {
			#expect(GuardCommand.run(arguments: ["g", "prompt"], input: Data(input.utf8), environment: environment, store: fixture.store, locator: locator) == nil)
		}
		#expect(GuardCommand.run(arguments: ["g"], input: Data(), environment: environment, store: fixture.store, locator: locator) == nil)
		#expect(GuardCommand.run(arguments: ["g", "bogus"], input: Data("{}".utf8), environment: environment, store: fixture.store, locator: locator) == nil)
	}

	@Test func replacedOrTruncatedTranscriptAllows() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		try fixture.append([GuardFixture.prompt("one", promptId: "p0"), GuardFixture.reply("1")])
		let engine = fixture.engine()
		_ = engine.handle(.sessionStart, input: fixture.input(source: "resume"), pid: 100)
		try FileManager.default.removeItem(at: fixture.transcript)
		try fixture.append([GuardFixture.prompt("elsewhere", promptId: "p-other")])
		#expect(engine.handle(.prompt, input: fixture.input(), pid: 100) == .allow)
	}

	@Test func commandPrintsTheBlockDecision() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		let locator = OwnerLocator(sessionsDirectory: fixture.directory) { $0 == 100 ? 1 : 100 }
		let environment = ["CLAUDE_PID": "100", "CLAUDE_CODE_ENTRYPOINT": "sdk-cli"]
		let start = try JSONEncoder().encode(["session_id": GuardFixture.session, "transcript_path": fixture.path, "source": "resume"])
		#expect(GuardCommand.run(arguments: ["g", "session-start"], input: start, environment: environment, store: fixture.store, locator: locator) == nil)
		try fixture.append([GuardFixture.prompt("elsewhere", promptId: "p-other")])
		let prompt = try JSONEncoder().encode(["session_id": GuardFixture.session, "transcript_path": fixture.path, "prompt": "hi", "prompt_id": "p1"])
		let output = try #require(GuardCommand.run(arguments: ["g", "prompt"], input: prompt, environment: environment, store: fixture.store, locator: locator))
		let json = try #require(try JSONSerialization.jsonObject(with: output) as? [String: String])
		#expect(json == ["decision": "block", "reason": ConversationGuard.blockReason])
	}

	@Test func deadProcessRecordsAreRemoved() throws {
		let fixture = try GuardFixture(alive: [100])
		defer { fixture.remove() }
		let engine = fixture.engine()
		_ = engine.handle(.stop, input: fixture.input(), pid: 200)
		_ = engine.handle(.stop, input: fixture.input(), pid: 100)
		#expect(fixture.store.load(sessionId: GuardFixture.session, pid: 200) != nil)
		_ = engine.handle(.sessionStart, input: fixture.input(source: "startup"), pid: 100)
		#expect(fixture.store.load(sessionId: GuardFixture.session, pid: 200) == nil)
		#expect(fixture.store.load(sessionId: GuardFixture.session, pid: 100) != nil)
	}

	@Test func ownerIsTheClaimedAncestorOrTheRegisteredOne() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		let parents: [Int32: Int32] = [10: 20, 20: 30, 30: 1]
		let locator = OwnerLocator(sessionsDirectory: fixture.directory) { parents[$0] }
		#expect(locator.owner(sessionId: "s", environment: ["CLAUDE_PID": "20"], start: 10) == 20)
		// A CLAUDE_PID that isn't an ancestor (inherited from some outer process) is ignored.
		#expect(locator.owner(sessionId: "s", environment: ["CLAUDE_PID": "99"], start: 10) == nil)
		try Data(#"{"pid":30,"sessionId":"s"}"#.utf8).write(to: fixture.directory.appending(path: "30.json"))
		#expect(locator.owner(sessionId: "s", environment: ["CLAUDE_PID": "99"], start: 10) == 30)
		#expect(locator.owner(sessionId: "other", environment: [:], start: 10) == nil)
	}
}
