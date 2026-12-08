import Foundation
import Testing
@testable import QuadUI

struct RelativeTimeTextTests {
	let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
	let locale = Locale(identifier: "en_US")

	private func text(age: TimeInterval, presentation: Date.AnchoredRelativeFormatStyle.Presentation = .named, unitsStyle: Date.AnchoredRelativeFormatStyle.UnitsStyle = .wide, capitalization: FormatStyleCapitalizationContext = .unknown) -> String {
		RelativeTimeText.style(now - age, presentation: presentation, unitsStyle: unitsStyle, capitalization: capitalization).locale(locale).format(now)
	}

	private func nextUpdate(age: TimeInterval) -> TimeInterval? {
		RelativeTimeText.style(now - age).locale(locale).discreteInput(after: now).map { $0.timeIntervalSince(now) }
	}

	@Test func keepsTodaysWording() {
		#expect(text(age: 7) == "7 seconds ago")
		#expect(text(age: 300) == "5 minutes ago")
		#expect(text(age: 2 * 3600) == "2 hours ago")
		#expect(text(age: 86400) == "yesterday")
		#expect(text(age: 7 * 86400) == "last week")
		#expect(text(age: 7, presentation: .numeric, unitsStyle: .abbreviated) == "7 sec. ago")
		#expect(text(age: 86400, capitalization: .beginningOfSentence) == "Yesterday")
	}

	@Test func matchesRelativeFormatStyle() {
		let current = Date.now
		for age: TimeInterval in [7, 45, 300, 2 * 3600, 30 * 3600, 3 * 86400, 8 * 86400, 40 * 86400] {
			let today = Date.RelativeFormatStyle(presentation: .named, locale: locale).format(current - age)
			let live = RelativeTimeText.style(current - age).locale(locale).format(Date.now)
			#expect(live == today)
		}
	}

	@Test func updatesEverySecondUnderAMinute() throws {
		let next = try #require(nextUpdate(age: 7))
		#expect(next > 0 && next <= 1)
	}

	@Test func updatesOnTheMinuteUnderAnHour() throws {
		let next = try #require(nextUpdate(age: 150))
		#expect(next > 1 && next <= 60)
		#expect(text(age: 150 + next) != text(age: 150))
	}

	@Test func updatesRarelyWhenOlder() throws {
		let next = try #require(nextUpdate(age: 2 * 3600))
		#expect(next >= 60)
	}

	@Test func futureDateCountsDownWithoutSpinning() throws {
		let next = try #require(nextUpdate(age: -7))
		#expect(next > 0 && next <= 1)
		#expect(text(age: -7) == "in 7 seconds")
	}

	@Test func successiveUpdatesAdvance() {
		let style = RelativeTimeText.style(now - 50).locale(locale)
		var date = now
		for _ in 0..<200 {
			guard let next = style.discreteInput(after: date) else { break }
			#expect(next > date)
			date = next
		}
		#expect(date.timeIntervalSince(now) > 3600)
	}
}
