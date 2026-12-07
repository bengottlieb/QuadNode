import Foundation

public extension String {
	/// The title without its leading square-bracket tags (`[M3S] Fix the login bug` → `Fix the login bug`): every
	/// leading `[…]` group and the whitespace after it. A title that is only tags comes back unchanged; `[]`, an unclosed
	/// `[` and other brackets are left alone.
	var withoutLeadingTags: String {
		let stripped = trimmingPrefix(/(\[[^\]\n]+\]\s*)+/)
		return stripped.isEmpty ? self : String(stripped)
	}
}
