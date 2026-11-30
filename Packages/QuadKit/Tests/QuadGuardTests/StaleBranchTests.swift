import Foundation
import Testing
import QuadModels
@testable import QuadGuardCore

/// S starts the session; A (still running) adds a turn; B's prompt is refused and the CLI writes B's notice
/// on B's stale leaf. A process resuming now loads that dead end (shapes and behavior seen live on 2.1.332).
struct StaleBranchTests {
	static func row(_ uuid: String, _ parent: String?, _ body: String) -> String {
		let parentJSON = parent.map { "\"\($0)\"" } ?? "null"
		return #"{"parentUuid":\#(parentJSON),"isSidechain":false,"uuid":"\#(uuid)","sessionId":"\#(GuardFixture.session)","entrypoint":"sdk-cli",\#(body)}"#
	}

	static let session = [
		row("u1", nil, #""type":"user","promptId":"p0","message":{"role":"user","content":"ready?"}"#),
		row("a1", "u1", #""type":"assistant","message":{"model":"haiku","role":"assistant","content":[{"type":"text","text":"ready"}]}"#),
		row("s1", "a1", #""type":"system","subtype":"stop_hook_summary""#),
	]
	static let turnA = [
		row("u2", "s1", #""type":"user","promptId":"pA","message":{"role":"user","content":"Remember PEACH"}"#),
		row("a2", "u2", #""type":"assistant","message":{"model":"haiku","role":"assistant","content":[{"type":"text","text":"ok"}]}"#),
		row("s2", "a2", #""type":"system","subtype":"stop_hook_summary""#),
	]
	static func notice(_ uuid: String, parent: String) -> String {
		row(uuid, parent, #""type":"system","subtype":"informational","content":"UserPromptSubmit operation blocked by hook","promptSubmitEnding":{"ending":{"kind":"blocked_by_hook","reason":"r"},"promptKept":false}"#)
	}
	static func checkpoint(_ leaf: String) -> String {
		#"{"type":"last-prompt","lastPrompt":"x","leafUuid":"\#(leaf)","sessionId":"\#(GuardFixture.session)"}"#
	}

	/// A new process resumes the transcript `lines`, then submits a prompt.
	func resumeThenPrompt(_ lines: [String], prompt: String = "hi", at time: Date = .now) throws -> (GuardFixture, GuardDecision) {
		let fixture = try GuardFixture()
		try fixture.append(lines)
		let engine = fixture.engine()
		_ = engine.handle(.sessionStart, input: fixture.input(source: "resume"), pid: 100, now: time)
		return (fixture, engine.handle(.prompt, input: fixture.input(prompt: prompt), pid: 100, now: time))
	}

	/// The hook runs after the CLI loaded the dead end, so this process is still blocked; the repair
	/// (one appended checkpoint on the newer turns) is for the next resume.
	@Test(arguments: ["n1", "s1"]) func resumingTheDeadEndRepairsAndIsBlocked(checkpoint: String) throws {
		let (fixture, decision) = try resumeThenPrompt(Self.session + Self.turnA + [Self.notice("n1", parent: "s1"), Self.notice("n2", parent: "n1"), Self.checkpoint(checkpoint)])
		defer { fixture.remove() }
		#expect(decision == .block(reason: ConversationGuard.staleBranchReason))
		let last = try String(contentsOf: fixture.transcript, encoding: .utf8).split(separator: "\n").last
		#expect(last == #"{"type":"last-prompt","leafUuid":"s2","sessionId":"\#(GuardFixture.session)"}"#)
		#expect(fixture.engine().handle(.prompt, input: fixture.input(prompt: "hi"), pid: 100) == .allow)
	}

	@Test func checkpointOnTheNewerTurnsAllows() throws {
		// After A exits, its last-prompt points into its branch and the CLI resumes that branch.
		let (fixture, decision) = try resumeThenPrompt(Self.session + Self.turnA + [Self.notice("n1", parent: "s1"), Self.checkpoint("s2")])
		defer { fixture.remove() }
		#expect(decision == .allow)
	}

	@Test func aRefusedPromptWithoutOtherTurnsAllows() throws {
		// Some other hook refused a prompt; nobody else wrote.
		let (fixture, decision) = try resumeThenPrompt(Self.session + [Self.notice("n1", parent: "s1"), Self.checkpoint("n1")])
		defer { fixture.remove() }
		#expect(decision == .allow)
	}

	@Test func newerRowsAfterTheNoticeAllow() throws {
		let (fixture, decision) = try resumeThenPrompt(Self.session + [Self.notice("n1", parent: "s1")] + Self.turnA)
		defer { fixture.remove() }
		#expect(decision == .allow)
	}

	@Test func onlyResumeChecks() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		try fixture.append(Self.session + Self.turnA + [Self.notice("n1", parent: "s1")])
		_ = fixture.engine().handle(.sessionStart, input: fixture.input(source: "startup"), pid: 100)
		#expect(fixture.engine().handle(.prompt, input: fixture.input(), pid: 100) == .allow)
	}
}
