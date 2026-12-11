import Foundation
import Testing
import QuadModels
import QuadSessions
@testable import QuadUI

/// The one exception to Continue in QuadNode's rules: answering a question card may take over an owner that waits on
/// that very AskUserQuestion. Everything else stays blocked as before.
struct TakeOverQuestionTests {
	static func session(pendingQuestion: String? = "toolu_q1") throws -> SessionSummary {
		var session = SessionSummary(id: "s1", fileURL: URL(filePath: "/tmp/s1.jsonl"), modified: .now, pendingAsk: "Which store?")
		session.owner = try JSONLines.decode(LiveSessionRecord.self, from: #"{"pid":1,"sessionId":"s1","status":"waiting","waitingFor":"input needed","entrypoint":"claude-desktop"}"#)
		session.pendingQuestionID = pendingQuestion
		return session
	}

	static func status(_ status: String = "waiting", waitingFor: String? = "input needed") -> SessionProcessStatus {
		SessionProcessStatus(phase: .waitingForYou, owner: SessionProcessStatus.Owner(app: .desktop, pid: 1, status: status, waitingFor: waitingFor, statusSince: .distantPast, isGuarded: true))
	}

	static func check(_ session: SessionSummary, _ status: SessionProcessStatus, answering: String?) -> TakeOverBlocker? {
		TakeOverBlocker.check(session: session, status: status, isGuardInstalled: true, hasHostedSession: false, answering: answering)
	}

	@Test func anOwnerWaitingOnThatQuestionMayBeTakenOverToAnswerIt() throws {
		let session = try Self.session()
		#expect(Self.check(session, Self.status(), answering: "toolu_q1") == nil)
		#expect(TakeOverBlocker.check(session: session, status: Self.status(), isGuardInstalled: true, hasHostedSession: false) == .waiting(app: "Desktop app", reason: "input needed"), "every other takeover stays blocked")
		#expect(Self.check(session, Self.status(), answering: nil) == .waiting(app: "Desktop app", reason: "input needed"))
	}

	@Test func otherWaitsAndOtherQuestionsStayBlocked() throws {
		let session = try Self.session()
		#expect(Self.check(session, Self.status(waitingFor: "permission prompt"), answering: "toolu_q1") == .waiting(app: "Desktop app", reason: "permission prompt"))
		#expect(Self.check(session, Self.status(waitingFor: "dialog open"), answering: "toolu_q1") != nil)
		#expect(Self.check(session, Self.status(), answering: "toolu_stale") != nil, "not the pending question")
		#expect(Self.check(try Self.session(pendingQuestion: nil), Self.status(), answering: "toolu_q1") != nil, "the pending entry isn't a question")
		var busy = Self.status()
		busy.phase = .inFlight
		#expect(Self.check(session, busy, answering: "toolu_q1") == .working(app: "Desktop app"))
		var withSubagent = Self.status()
		withSubagent.subagents = [SessionProcessStatus.SubagentActivity(id: "a1")]
		#expect(Self.check(session, withSubagent, answering: "toolu_q1") != nil)
		#expect(TakeOverBlocker.check(session: session, status: Self.status(), isGuardInstalled: false, hasHostedSession: false, answering: "toolu_q1") == .guardNotInstalled)
	}

	@Test func theWarningNamesTheApp() {
		#expect(TakeOverBlocker.questionWarning(app: "Desktop app") == "Don’t answer it in Desktop app afterwards: that would split the session.")
	}
}
