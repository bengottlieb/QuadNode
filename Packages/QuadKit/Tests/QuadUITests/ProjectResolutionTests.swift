import Foundation
import Synchronization
import Testing
import QuadSessions
@testable import QuadUI

/// Project grouping reads only cached keys on the main actor, and a resolver that blocks holds up neither the
/// session list nor the other paths.
@MainActor struct ProjectResolutionTests {
	/// Counts calls; paths in `blocked` don't return until `release()`.
	final class FakeResolver: ProjectResolving {
		let calls = Mutex(0)
		let blocked: Set<String>
		private let isReleased = Atomic(false)

		init(blocking blocked: Set<String> = []) {
			self.blocked = blocked
		}

		func project(forPath cwd: String) -> ProjectKey {
			calls.withLock { $0 += 1 }
			while blocked.contains(cwd), !isReleased.load(ordering: .acquiring) { Thread.sleep(forTimeInterval: 0.005) }
			return .repo("/repos" + cwd)
		}

		func release() { isReleased.store(true, ordering: .releasing) }
	}

	private func session(_ id: String, cwd: String) -> SessionSummary {
		SessionSummary(id: id, fileURL: URL(filePath: "/dev/null"), cwd: cwd, modified: .now)
	}

	/// Polls (yielding the main actor) until `condition` holds or about two seconds pass.
	private func eventually(_ condition: () -> Bool) async -> Bool {
		for _ in 0..<200 where !condition() { try? await Task.sleep(for: .milliseconds(10)) }
		return condition()
	}

	@Test func treeAndBoardReadOnlyCachedKeys() async {
		let resolver = FakeResolver()
		let workspace = Workspace(store: DemoSessionStore(), projects: resolver)
		workspace.sessions = [session("a", cwd: "/x"), session("b", cwd: "/x"), session("c", cwd: "/y")]
		#expect(workspace.sessionTree().projects.map(\.key).sorted { $0.id < $1.id } == [.folder("/x"), .folder("/y")])
		_ = workspace.board()
		#expect(resolver.calls.withLock { $0 } == 0)

		await workspace.resolveProjects().value
		#expect(resolver.calls.withLock { $0 } == 2)
		for _ in 0..<3 { _ = workspace.sessionTree(); _ = workspace.board() }
		await workspace.resolveProjects().value
		#expect(resolver.calls.withLock { $0 } == 2)
		#expect(workspace.sessionTree().projects.map(\.key.rootPath).sorted() == ["/repos/x", "/repos/y"])
	}

	@Test func blockedPathDoesNotHoldUpTheOthers() async {
		let resolver = FakeResolver(blocking: ["/slow"])
		defer { resolver.release() }
		let workspace = Workspace(store: DemoSessionStore(), projects: resolver)
		workspace.sessions = [session("a", cwd: "/fast"), session("b", cwd: "/slow")]
		let resolution = workspace.resolveProjects()
		#expect(await eventually { workspace.projectKeys["/fast"] != nil })
		#expect(workspace.projectKeys["/slow"] == nil)
		#expect(workspace.sessionTree().projects.map(\.key.rootPath).sorted() == ["/repos/fast", "/slow"])

		resolver.release()
		await resolution.value
		#expect(workspace.project(for: workspace.sessions[1]) == .repo("/repos/slow"))
	}

	@Test func refreshListsSessionsWhileEveryPathIsBlocked() async {
		let resolver = FakeResolver(blocking: Set(DemoFixtures.sessions(now: .now).compactMap(\.cwd)))
		defer { resolver.release() }
		let workspace = Workspace(store: DemoSessionStore(), projects: resolver)
		await workspace.refresh()
		#expect(workspace.sessions.count == 14)
		#expect(workspace.sessionTree().projects.reduce(0) { $0 + $1.count } == 14)
		#expect(workspace.projectKeys.isEmpty)
	}
}
