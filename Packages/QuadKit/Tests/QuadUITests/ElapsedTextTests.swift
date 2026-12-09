import Foundation
import Testing
@testable import QuadUI

struct ElapsedTextTests {
	@Test func underFourHoursKeepsRelativeForm() {
		#expect(ElapsedText.coarse(3 * 3600 + 59 * 60) == nil)
	}

	@Test func fourHoursAndMoreShowsHoursOnly() {
		#expect(ElapsedText.coarse(4 * 3600) == "4 hr")
		#expect(ElapsedText.coarse(16 * 3600 + 39 * 60) == "16 hr")
	}

	@Test func pastADayShowsDaysOnly() {
		#expect(ElapsedText.coarse(50 * 3600) == "2 days")
	}
}
