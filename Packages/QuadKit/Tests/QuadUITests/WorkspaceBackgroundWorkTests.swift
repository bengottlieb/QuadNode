import Foundation
import Testing
@testable import QuadUI

/// The app-lifetime loops start once per workspace, without any window, and load the session list.
@MainActor struct WorkspaceBackgroundWorkTests {
	@Test func startsOnceAndLoadsSessions() async {
		let workspace = Workspace(store: DemoSessionStore())
		#expect(workspace.backgroundWork.isEmpty)
		workspace.startBackgroundWork()
		let started = workspace.backgroundWork
		workspace.startBackgroundWork()
		#expect(started.count == 5)
		#expect(workspace.backgroundWork.count == started.count)
		for _ in 0..<200 where workspace.sessions.isEmpty { try? await Task.sleep(for: .milliseconds(10)) }
		#expect(!workspace.sessions.isEmpty)
		workspace.backgroundWork.forEach { $0.cancel() }
	}
}
