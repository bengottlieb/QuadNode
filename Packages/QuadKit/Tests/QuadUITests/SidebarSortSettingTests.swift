import Foundation
import Testing
import QuadSessions
@testable import QuadUI

/// The persisted Sort By / Group By choices: round trip, and garbage or unknown values reading as Recent + Project.
struct SidebarSortSettingTests {
	let defaults = UserDefaults(suiteName: "SidebarSortSettingTests-\(UUID().uuidString)")!

	@Test func roundTripsBothChoices() {
		SidebarSortOrderSetting.set(.alphabetical, in: defaults)
		SidebarGroupingSetting.set(.session, in: defaults)
		#expect(SidebarSortOrderSetting.from(userDefaults: defaults) == .alphabetical)
		#expect(SidebarGroupingSetting.from(userDefaults: defaults) == .session)
	}

	@Test func missingOrUnknownValuesFallBackToRecentByProject() {
		#expect(SidebarSortOrderSetting.from(userDefaults: defaults) ?? SidebarSortOrderSetting.defaultValue == .recent)
		#expect(SidebarGroupingSetting.from(userDefaults: defaults) ?? SidebarGroupingSetting.defaultValue == .project)
		defaults.set("byMood", forKey: SidebarSortOrderSetting.name)
		defaults.set(42, forKey: SidebarGroupingSetting.name)
		#expect(SidebarSortOrderSetting.from(userDefaults: defaults) ?? SidebarSortOrderSetting.defaultValue == .recent)
		#expect(SidebarGroupingSetting.from(userDefaults: defaults) ?? SidebarGroupingSetting.defaultValue == .project)
	}

	/// The choices have their own keys, so a filter stored before them still restores its collection and tags.
	@Test func filterStoredBeforeTheSortMenuStillRestores() {
		let restored = SidebarFilterStorage(stored: #"{"collection":"Expensive","tags":["ui"],"showsAutomationSessions":true}"#)
		#expect(restored.filter == SessionFilter(collection: .expensive, tags: ["ui"]))
		#expect(restored.showsAutomationSessions)
	}
}
