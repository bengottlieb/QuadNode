import Foundation
import Testing
import QuadModels
@testable import QuadSessions

struct UsageLimitTests {
	typealias L = StatusLines
	let utc = TimeZone(identifier: "UTC")!
	/// 2027-01-15 08:00:00 UTC.
	let errorAt = Date(timeIntervalSince1970: 1_800_000_000)

	func limitReply(_ text: String, at t: Double) -> String {
		L.entry("assistant", t, ["message": ["id": "msg_l\(t)", "role": "assistant", "model": "<synthetic>", "content": [["type": "text", "text": text]]], "error": "rate_limit", "isApiErrorMessage": true])
	}

	@Test func clockTimesAfterResetsAreTheNextSuchTime() {
		let at3pm = UsageLimitReset.date(in: "You've hit your limit · resets 3pm", after: errorAt, timeZone: utc)
		#expect(at3pm == errorAt.addingTimeInterval(7 * 3600))
		#expect(UsageLimitReset.date(in: "Limit reached · resets at 9:30 am", after: errorAt, timeZone: utc) == errorAt.addingTimeInterval(90 * 60))
		let london = UsageLimitReset.date(in: "resets 3pm (Europe/London)", after: errorAt, timeZone: TimeZone(identifier: "America/Los_Angeles")!)
		#expect(london == at3pm)
	}

	@Test func epochsAndISODatesAreRead() {
		#expect(UsageLimitReset.date(in: "Claude AI usage limit reached|1800003600", after: errorAt) == errorAt.addingTimeInterval(3600))
		#expect(UsageLimitReset.date(in: "Try again after 2027-01-15T10:00:00Z.", after: errorAt) == Date(timeIntervalSince1970: 1_800_007_200))
	}

	@Test func anythingUnsureIsNil() {
		let texts = ["You've reached your Fable 5 limit. Run /usage-credits to continue.", "resets 13pm", "resets 3:75pm", "resets Dec 12 at 3pm", "resets 3pm (Not/AZone)", "resets 3pmish", "limit|1700000000", "limit|1900000000"]
		for text in texts { #expect(UsageLimitReset.date(in: text, after: errorAt, timeZone: utc) == nil, "\(text)") }
	}

	@Test func aSyntheticLimitReplyIsAUsageLimitUntilTheNextTurn() throws {
		let lines = [L.prompt("Go", at: 0), limitReply("Claude AI usage limit reached|1800007200", at: 1), L.system("stop_hook_summary", at: 2)]
		var status = SessionProcessStatus(phase: .idle)
		status.apiError = try L.fold(lines).apiError
		#expect(status.usageLimit(now: L.start) == .init(since: L.start.addingTimeInterval(1), resetsAt: Date(timeIntervalSince1970: 1_800_007_200)))
		#expect(status.usageLimit(now: Date(timeIntervalSince1970: 1_800_007_200)) == nil)
		#expect(try L.fold(lines + [L.prompt("Again", at: 9)]).apiError == nil)
		#expect(try L.fold(lines + [L.text("Back", at: 9)]).apiError == nil)
	}

	@Test func aRetriedRateLimitIsNotAUsageLimit() {
		var status = SessionProcessStatus(phase: .inFlight)
		status.apiError = .init(message: "Rate limited", isRateLimit: true, retryAttempt: 2, maxRetries: 10)
		#expect(status.usageLimit() == nil)
		status.apiError = .init(message: "Overloaded")
		#expect(status.usageLimit() == nil)
		status.apiError = .init(message: "You've reached your limit.", isRateLimit: true)
		#expect(status.usageLimit() == .init())
	}
}
