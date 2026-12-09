import Testing
import QuadModels
@testable import QuadSessions

/// The full-sentence tooltip of an unresolved session.
struct SessionResolutionExplanationTests {
	let running = "Unresolved: this session is still running a turn or background work, or waiting for you mid-turn."

	@Test func resolvedHasNone() {
		#expect(SessionResolution.resolved.explanation == nil)
		#expect(SessionResolution(changes: PendingChanges()).explanation == nil)
	}

	@Test func runningOnly() {
		#expect(SessionResolution(isRunning: true).explanation == running)
	}

	@Test func changesOnly() {
		#expect(SessionResolution(changes: PendingChanges(hasUncommitted: true)).explanation == "Unresolved: this is the newest session in its working copy, which has uncommitted changes. Commit or discard them to resolve it.")
		#expect(SessionResolution(changes: PendingChanges(hasUncommitted: true, unpushedCount: 2)).explanation == "Unresolved: this is the newest session in its working copy, which has uncommitted changes and 2 unpushed commits. Commit or discard the changes and push the commits to resolve it.")
		#expect(SessionResolution(changes: PendingChanges(unpushedCount: 1)).explanation == "Unresolved: this is the newest session in its working copy, which has 1 unpushed commit. Push it to resolve it.")
		#expect(SessionResolution(changes: PendingChanges(unpushedCount: 3)).explanation == "Unresolved: this is the newest session in its working copy, which has 3 unpushed commits. Push them to resolve it.")
	}

	@Test func runningWithChanges() {
		let resolution = SessionResolution(isRunning: true, changes: PendingChanges(hasUncommitted: true, unpushedCount: 1))
		#expect(resolution.explanation == running + " It's also the newest session in its working copy, which has uncommitted changes and 1 unpushed commit. Commit or discard the changes and push the commits to resolve it.")
	}
}
