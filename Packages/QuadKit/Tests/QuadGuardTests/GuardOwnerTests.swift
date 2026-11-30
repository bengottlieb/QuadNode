import Foundation
import Testing
@testable import QuadGuardCore

/// Whether an owner process has the guard loaded, from the guard's records (`GuardStore.isGuarding`).
struct GuardOwnerTests {
	private let session = GuardFixture.session
	private let written = Date(timeIntervalSince1970: 1_800_000_000)

	@Test func aRecordForTheSessionAndPidMeansGuarded() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		fixture.store.save(GuardRecord(sessionId: session, pid: 100, snapshot: nil, now: written))
		#expect(fixture.store.isGuarding(sessionId: session, pid: 100, processStart: written.addingTimeInterval(-60)))
		#expect(fixture.store.isGuarding(sessionId: session, pid: 100, processStart: nil))
	}

	@Test func noRecordOrAnotherPidOrSessionIsNotGuarded() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		#expect(!fixture.store.isGuarding(sessionId: session, pid: 100, processStart: nil))
		fixture.store.save(GuardRecord(sessionId: session, pid: 100, snapshot: nil, now: written))
		#expect(!fixture.store.isGuarding(sessionId: session, pid: 200, processStart: nil))
		#expect(!fixture.store.isGuarding(sessionId: "another-session", pid: 100, processStart: nil))
	}

	@Test func aRecordFromBeforeTheProcessStartedBelongsToAReusedPid() throws {
		let fixture = try GuardFixture()
		defer { fixture.remove() }
		fixture.store.save(GuardRecord(sessionId: session, pid: 100, snapshot: nil, now: written))
		#expect(!fixture.store.isGuarding(sessionId: session, pid: 100, processStart: written.addingTimeInterval(3_600)))
	}

	@Test func readsThisProcessesStartTime() throws {
		let start = try #require(GuardStore.processStart(getpid()))
		#expect(start <= .now && start > .now.addingTimeInterval(-86_400))
		#expect(GuardStore.processStart(-1) == nil)
	}
}
