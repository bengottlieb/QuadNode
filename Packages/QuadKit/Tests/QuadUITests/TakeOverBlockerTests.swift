import Foundation
import Testing
import QuadSessions
#if os(macOS)
	import QuadGuardCore
#endif
@testable import QuadUI

/// When Continue in QuadNode (`TakeOverBlocker`) is enabled, and the reason shown when it isn't, over the demo sessions (one per phase).
@MainActor struct TakeOverBlockerTests {
	private func demoWorkspace(guardInstalled: Bool) async -> Workspace {
		let workspace = Workspace(store: DemoSessionStore(), metadata: SessionMetadataStore(entries: DemoFixtures.metadata(now: .now)), projects: DemoFixtures.projects)
		workspace.isGuardInstalled = guardInstalled
		workspace.checksGuard = false
		await workspace.refresh()
		return workspace
	}

	private func blocker(_ id: String, in workspace: Workspace) throws -> TakeOverBlocker? {
		let session = try #require(workspace.sessions.first { $0.id == id })
		return workspace.takeOverBlocker(for: session)
	}

	@Test func anIdleSessionOfAnotherAppNeedsTheGuard() async throws {
		#expect(try blocker("demo-flaky", in: await demoWorkspace(guardInstalled: false)) == .guardNotInstalled)
		#expect(try blocker("demo-flaky", in: await demoWorkspace(guardInstalled: true)) == nil)
		#expect(TakeOverBlocker.guardNotInstalled.message == "Guard not installed — turn it on in Settings")
	}

	@Test func busyOrWaitingSessionsSayWhy() async throws {
		let workspace = await demoWorkspace(guardInstalled: true)
		#expect(try blocker("demo-live", in: workspace) == .working(app: "Terminal"))
		#expect(try blocker("demo-approve", in: workspace) == .waiting(app: "Desktop app", reason: "permission prompt"))
		#expect(try blocker("demo-devserver", in: workspace) == .backgroundWork(app: "Terminal"))
		#expect(try blocker("demo-stalled", in: workspace) == .stalled(app: "Terminal"))
		#expect(TakeOverBlocker.waiting(app: "Desktop app", reason: "permission prompt").message == "Waiting for a permission prompt in Desktop app")
		#expect(TakeOverBlocker.waiting(app: "Terminal", reason: "input needed").message == "Waiting for an answer in Terminal")
		#expect(TakeOverBlocker.working(app: "Terminal").message == "Session is working in Terminal")
	}

	@Test func sessionsNoOtherAppOwnsAreResumedInstead() async throws {
		let workspace = await demoWorkspace(guardInstalled: true)
		#expect(try blocker("demo-crashed", in: workspace) == .notOwnedElsewhere)
		#expect(try blocker(DemoFixtures.renameSessionId, in: workspace) == .notOwnedElsewhere)
	}

	@Test func theGuardIsCheckedBeforeTheSessionsState() async throws {
		#expect(try blocker("demo-live", in: await demoWorkspace(guardInstalled: false)) == .guardNotInstalled)
	}

	@Test func anOwnerTheGuardDoesntProtectYetCantBeTakenOver() async throws {
		let workspace = await demoWorkspace(guardInstalled: true)
		#expect(try blocker("demo-unguarded", in: workspace) == .ownerNotGuarded(app: "Terminal"))
		#expect(TakeOverBlocker.ownerNotGuarded(app: "Terminal").message == "Guard not active in Terminal yet — it starts with the next prompt there")
		#expect(try blocker("demo-unguarded", in: await demoWorkspace(guardInstalled: false)) == .guardNotInstalled)
	}

	@Test func anUnguardedOwnerComesBeforeTheSessionsState() async throws {
		let workspace = await demoWorkspace(guardInstalled: true)
		let session = try #require(workspace.sessions.first { $0.id == "demo-live" })
		var status = try #require(workspace.processStatuses["demo-live"])
		status.owner?.isGuarded = false
		#expect(TakeOverBlocker.check(session: session, status: status, isGuardInstalled: true, hasHostedSession: false) == .ownerNotGuarded(app: "Terminal"))
		status.owner?.isGuarded = nil
		#expect(TakeOverBlocker.check(session: session, status: status, isGuardInstalled: true, hasHostedSession: false) == .ownerNotGuarded(app: "Terminal"))
		status.owner?.isGuarded = true
		#expect(TakeOverBlocker.check(session: session, status: status, isGuardInstalled: true, hasHostedSession: false) == .working(app: "Terminal"))
	}

	@Test func everyLiveOwnerNeedsAnActiveGuard() async throws {
		let workspace = await demoWorkspace(guardInstalled: true)
		let session = try #require(workspace.sessions.first { $0.id == "demo-flaky" })
		var status = try #require(workspace.processStatuses["demo-flaky"])
		status.otherOwners = [.init(app: .vscode, pid: 2)]
		#expect(TakeOverBlocker.check(session: session, status: status, isGuardInstalled: true, hasHostedSession: false) == .ownerNotGuarded(app: "VS Code"))
		status.otherOwners[0].isGuarded = true
		#expect(TakeOverBlocker.check(session: session, status: status, isGuardInstalled: true, hasHostedSession: false) == nil)
		status.otherOwners[0].app = .quadNode
		#expect(TakeOverBlocker.check(session: session, status: status, isGuardInstalled: true, hasHostedSession: false) == .alreadyHere)
	}

	@Test func anIdleOwnerThatIsntQuietYetIsSettling() async throws {
		let workspace = await demoWorkspace(guardInstalled: true)
		let session = try #require(workspace.sessions.first { $0.id == "demo-flaky" })
		var status = try #require(workspace.processStatuses["demo-flaky"])
		status.canTakeOver = false
		#expect(TakeOverBlocker.check(session: session, status: status, isGuardInstalled: true, hasHostedSession: false) == .settling)
		#expect(TakeOverBlocker.check(session: session, status: status, isGuardInstalled: true, hasHostedSession: true) == .alreadyHere)
		status.owner?.app = .quadNode
		#expect(TakeOverBlocker.check(session: session, status: status, isGuardInstalled: true, hasHostedSession: false) == .alreadyHere)
	}
}

#if os(macOS)
	extension TakeOverBlockerTests {
		@Test func secondaryOwnerGuardStateComesFromItsOwnRecord() async throws {
			let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
			defer { try? FileManager.default.removeItem(at: directory) }
			let store = GuardStore(directory: directory)
			let session = "guarded"
			var status = SessionProcessStatus(phase: .idle, owner: .init(app: .terminal, pid: getpid()))
			status.otherOwners = [.init(app: .desktop, pid: getppid())]
			store.save(GuardRecord(sessionId: session, pid: getpid(), snapshot: nil, now: .now))
			let first = await Workspace.markingGuardedOwners([session: status], store: store)[session]
			#expect(first?.owner?.isGuarded == true)
			#expect(first?.otherOwners.first?.isGuarded == false)
			store.save(GuardRecord(sessionId: session, pid: getppid(), snapshot: nil, now: .now))
			let second = await Workspace.markingGuardedOwners([session: status], store: store)[session]
			#expect(second?.otherOwners.first?.isGuarded == true)
		}
	}
#endif
