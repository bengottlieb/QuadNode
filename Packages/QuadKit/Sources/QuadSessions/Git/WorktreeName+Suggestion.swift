import Foundation

extension WorktreeName {
	/// A short adjective-noun name (`brisk-otter`) whose folder isn't in `taken`; a number is appended once a few random
	/// picks all collide.
	public static func suggestion(avoiding taken: Set<String>) -> String {
		var generator = SystemRandomNumberGenerator()
		return suggestion(avoiding: taken, using: &generator)
	}

	public static func suggestion(avoiding taken: Set<String>, using generator: inout some RandomNumberGenerator) -> String {
		var base = ""
		for _ in 0..<8 {
			base = (adjectives.randomElement(using: &generator) ?? "new") + "-" + (nouns.randomElement(using: &generator) ?? "worktree")
			if !taken.contains(base) { return base }
		}
		var number = 2
		while taken.contains("\(base)-\(number)") { number += 1 }
		return "\(base)-\(number)"
	}

	static let adjectives = ["amber", "brisk", "calm", "clever", "eager", "gentle", "keen", "lively", "lucky", "mellow", "nimble", "quiet", "rapid", "sunny", "swift", "tidy"]
	static let nouns = ["badger", "comet", "falcon", "fern", "harbor", "heron", "lantern", "maple", "meadow", "otter", "pebble", "river", "sparrow", "summit", "willow", "zephyr"]
}
