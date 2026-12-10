import SwiftUI

/// Colours named for what they mean, not their hue: `.foregroundStyle(.failure)`, `Color.diffAdded.opacity(0.18)`.
/// System colours, so they follow dark mode and increased contrast. A session's state takes its colour from
/// `SessionStateStyle`; don't write `.orange`, `.red` or `.green` for a state, a result or a diff.
extension ShapeStyle where Self == Color {
	/// Something waits on you: a session needing you, an approval.
	static var needsYou: Color { .orange }
	/// Went right: a tool call that succeeded, a session marked done.
	static var success: Color { .green }
	/// Went wrong: errors, failed tool calls, a crashed or exited process.
	static var failure: Color { .red }
	/// Might be wrong: a stalled process.
	static var warning: Color { .yellow }
	/// Showing a session as it happens (the live banners).
	static var live: Color { .green }
	/// Lines a diff adds.
	static var diffAdded: Color { .green }
	/// Lines a diff removes.
	static var diffRemoved: Color { .red }
}
