import Foundation
import Testing
@testable import QuadUI

/// Titles keep their tags until the user turns the setting on.
struct HidesTitleTagsSettingTests {
	let defaults = UserDefaults(suiteName: "HidesTitleTagsSettingTests-\(UUID().uuidString)")!

	@Test func defaultsToOff() {
		#expect(HidesTitleTagsSetting.defaultValue == false)
		#expect((HidesTitleTagsSetting.from(userDefaults: defaults) ?? HidesTitleTagsSetting.defaultValue) == false)
	}
}
