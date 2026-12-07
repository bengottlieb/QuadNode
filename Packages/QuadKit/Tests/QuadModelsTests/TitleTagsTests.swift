import Testing
import QuadModels

/// Leading `[tag]` groups come off a displayed title; anything else stays.
struct TitleTagsTests {
	@Test(arguments: [
		("[M3S] Fix the login bug", "Fix the login bug"),
		("[A][B]  x", "x"),
		("[M3S]Fix", "Fix"),
		("[M3S]", "[M3S]"),
		("[A] [B] ", "[A] [B] "),
		("Fix the login bug", "Fix the login bug"),
		("Fix [M3S] later", "Fix [M3S] later"),
		("[M3S Fix", "[M3S Fix"),
		("[] x", "[] x"),
		("(cloud) x", "(cloud) x"),
	])
	func stripsLeadingTags(title: String, expected: String) {
		#expect(title.withoutLeadingTags == expected)
	}
}
