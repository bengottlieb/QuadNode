import Foundation
import Testing
@testable import QuadSessions

struct SessionDateSectionsTests {
	/// Noon on a fixed day, in a fixed time zone.
	static let calendar: Calendar = {
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = TimeZone(identifier: "UTC")!
		return calendar
	}()
	static let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 12))!

	static func session(_ id: String, daysAgo: Double, hours: Double = 0) -> SessionSummary {
		SessionSummary(id: id, fileURL: URL(filePath: "/dev/null"), cwd: "/r/App", modified: now - daysAgo * 86_400 - hours * 3_600)
	}

	@Test func bucketsByCalendarDayNewestFirst() {
		let sessions = [
			Self.session("today-early", daysAgo: 0, hours: 11),
			Self.session("yesterday-late", daysAgo: 0, hours: 13),
			Self.session("today-now", daysAgo: 0),
			Self.session("week-2", daysAgo: 2),
			Self.session("week-7", daysAgo: 7),
			Self.session("month-8", daysAgo: 8),
			Self.session("month-30", daysAgo: 30),
			Self.session("earlier", daysAgo: 31),
			Self.session("future", daysAgo: -0.1),
		]
		let sections = SessionDateSections(sessions: sessions, now: Self.now, calendar: Self.calendar).sections
		#expect(sections.map(\.bucket) == [.today, .yesterday, .previous7Days, .previous30Days, .earlier])
		#expect(sections.map(\.bucket.title) == ["Today", "Yesterday", "Previous 7 Days", "Previous 30 Days", "Earlier"])
		#expect(sections[0].sessions.map(\.id) == ["future", "today-now", "today-early"])
		#expect(sections[1].sessions.map(\.id) == ["yesterday-late"])
		#expect(sections[2].sessions.map(\.id) == ["week-2", "week-7"])
		#expect(sections[3].sessions.map(\.id) == ["month-8", "month-30"])
		#expect(sections[4].sessions.map(\.id) == ["earlier"])
	}

	@Test func emptyBucketsAreLeftOut() {
		let sections = SessionDateSections(sessions: [Self.session("a", daysAgo: 40), Self.session("b", daysAgo: 0)], now: Self.now, calendar: Self.calendar).sections
		#expect(sections.map(\.bucket) == [.today, .earlier])
		#expect(SessionDateSections(sessions: [], now: Self.now, calendar: Self.calendar).sections.isEmpty)
	}
}
