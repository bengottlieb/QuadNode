import Foundation
import Testing
import QuadModels
@testable import QuadGuardCore

/// A moved session's mark (`<guard dir>/moved/<sessionId>.json`) and the guard refusing every prompt while it exists.
struct MovedMarkTests {
	let session = GuardFixture.session
	let mark = MovedMark(moveID: UUID(), targetNodeID: "node-b", targetNodeName: "Studio", state: .pending, snapshotSize: 4096, at: Date(timeIntervalSince1970: 1_800_000_000))
	var moved: GuardDecision { .block(reason: SessionGuard.movedReason(to: "Studio")) }

	@Test func storeWritesReadsAndClearsTheMark() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		#expect(fixture.store.movedMark(sessionId: session) == nil)
		try fixture.store.writeMovedMark(mark, sessionId: session)
		#expect(FileManager.default.fileExists(atPath: fixture.store.directory.appending(path: "moved/\(session).json").path))
		#expect(fixture.store.movedMark(sessionId: session) == mark)
		var committed = mark
		committed.state = .moved
		try fixture.store.writeMovedMark(committed, sessionId: session)
		#expect(fixture.store.movedMark(sessionId: session)?.state == .moved)
		try fixture.store.clearMovedMark(sessionId: session)
		#expect(fixture.store.movedMark(sessionId: session) == nil)
		try fixture.store.clearMovedMark(sessionId: session)
		#expect(throws: (any Error).self) { try fixture.store.writeMovedMark(mark, sessionId: "../escape") }
		#expect(fixture.store.movedMark(sessionId: "../escape") == nil)
	}

	@Test func unreadableMarkFailsOpen() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		try FileManager.default.createDirectory(at: fixture.store.movedDirectory, withIntermediateDirectories: true)
		try Data(#"{"state":"elsewhere"}"#.utf8).write(to: fixture.store.movedDirectory.appending(path: "\(session).json"))
		#expect(fixture.store.movedMark(sessionId: session) == nil)
		#expect(fixture.engine().handle(.prompt, input: fixture.input(), pid: 100) == .allow)
	}

	@Test func markBlocksEveryPromptWithoutAResendEscape() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		try fixture.append([GuardFixture.prompt("one", promptId: "p0"), GuardFixture.reply("1")])
		let engine = fixture.engine()
		_ = engine.handle(.sessionStart, input: fixture.input(source: "resume"), pid: 100)
		#expect(engine.handle(.prompt, input: fixture.input(promptId: "p1"), pid: 100) == .allow)
		try fixture.store.writeMovedMark(mark, sessionId: session)
		#expect(engine.handle(.prompt, input: fixture.input(prompt: "again", promptId: "p2"), pid: 100) == moved)
		#expect(engine.handle(.prompt, input: fixture.input(prompt: "again", promptId: "p3"), pid: 100) == moved)
		// A process started after the mark was written, and one with no transcript path, are refused too.
		_ = engine.handle(.sessionStart, input: fixture.input(source: "resume"), pid: 200)
		#expect(engine.handle(.prompt, input: fixture.input(), pid: 200) == moved)
		#expect(engine.handle(.prompt, input: HookInput(sessionId: session, prompt: "x"), pid: 200) == moved)
		#expect(engine.handle(.stop, input: fixture.input(), pid: 100) == .allow)
		try fixture.store.clearMovedMark(sessionId: session)
		#expect(engine.handle(.prompt, input: fixture.input(prompt: "back", promptId: "p4"), pid: 200) == .allow)
	}

	@Test func helperCommandBlocksEvenWithoutAnOwner() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		try fixture.store.writeMovedMark(mark, sessionId: session)
		let locator = OwnerLocator(sessionsDirectory: fixture.directory.appending(path: "sessions"), parentOf: { _ in nil })
		let prompt = try JSONEncoder().encode(["session_id": session, "transcript_path": fixture.path, "prompt": "hi", "prompt_id": "p1"])
		let output = try #require(GuardCommand.run(arguments: ["g", "prompt"], input: prompt, environment: [:], store: fixture.store, locator: locator))
		let json = try #require(try JSONSerialization.jsonObject(with: output) as? [String: String])
		#expect(json == ["decision": "block", "reason": SessionGuard.movedReason(to: "Studio")])
		#expect(GuardCommand.run(arguments: ["g", "stop"], input: prompt, environment: [:], store: fixture.store, locator: locator) == nil)
	}

	@Test func movedReasonIsAGuardReason() {
		#expect(SessionGuard.isGuardReason(SessionGuard.movedReason(to: "Studio")))
		#expect(SessionGuard.movedReason(to: "Studio").contains("moved to Studio."))
		#expect(SessionGuard.movedReason(to: "  ").contains("moved to another Mac."))
		#expect(!SessionGuard.isGuardReason("A hook blocked this."))
	}
}
