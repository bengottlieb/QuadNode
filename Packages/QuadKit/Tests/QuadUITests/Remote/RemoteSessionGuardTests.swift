import Foundation
import QuadModels
import QuadSessions
import Synchronization
import Testing
@testable import QuadUI

/// Nothing local can be done with another Mac's session: no resume, fork, take-over, hosting, delete, desktop app,
/// transcript or process status.
@MainActor struct RemoteSessionGuardTests {
	typealias F = RemoteFixtures

	/// Fails the test whenever it's asked about a remote session; records the local ones asked for statuses.
	final class LocalOnlyStore: SessionStore {
		let statusRequests = Mutex<[[String]]>([])

		func sessions() async throws -> [SessionSummary] { [] }
		func liveSessions() async throws -> [LiveSessionRecord] { [] }

		func entries(for session: SessionSummary) async throws -> [TranscriptEntry] {
			Self.refuse([session], "entries")
			return []
		}

		func tail(_ session: SessionSummary) -> AsyncThrowingStream<TranscriptEntry, any Error> {
			Self.refuse([session], "tail")
			return AsyncThrowingStream { $0.finish() }
		}

		func processStatuses(for sessions: [SessionSummary]) async -> [String: SessionProcessStatus] {
			Self.refuse(sessions, "processStatuses")
			statusRequests.withLock { $0.append(sessions.map(\.id)) }
			return [:]
		}

		func delete(_ session: SessionSummary) async throws {
			Self.refuse([session], "delete")
		}

		static func refuse(_ sessions: [SessionSummary], _ call: String) {
			if sessions.contains(where: \.isRemote) { Issue.record("\(call) was asked about a remote session") }
		}
	}

	let store = LocalOnlyStore()

	private func workspace() -> Workspace {
		let workspace = F.workspace(store: store, local: [F.local("abc")], nodes: [F.node(sessions: [F.session("abc", phase: .idle)])])
		workspace.desktopSessions = ["abc": [.init(desktopId: "local_00000000-0000-4000-8000-0000000000a2")]]
		// Lists the remote copy of local "abc" too, so its local records are at hand to leak.
		workspace.showsOwnSessionsFromOtherNodes = true
		workspace.updateVisibleSessions()
		return workspace
	}

	@Test func everyLocalActionIsUnavailable() throws {
		let workspace = workspace()
		let local = try #require(workspace.session("abc"))
		let remote = try #require(workspace.session("node:studio:abc"))
		#expect(workspace.desktopSessionID(for: local) == "abc")
		#expect(!workspace.canDelete(remote) && !workspace.canContinue(remote) && remote.isReadOnly)
		#expect(workspace.takeOverBlocker(for: remote) == .onAnotherMac)
		#expect(workspace.hostedSession(for: remote) == nil)
		#expect(workspace.desktopSessionID(for: remote) == nil && workspace.desktopAppLabels(for: remote).isEmpty)
		workspace.selection = .session(remote.id)
		#expect(workspace.selectedDesktopSessionID == nil && workspace.selectedHostedSession == nil)
	}

	@Test func actionsCalledAnywayDoNothing() async throws {
		let workspace = workspace()
		let remote = try #require(workspace.session("node:studio:abc"))
		await workspace.delete(remote)
		#expect(workspace.deleteError != nil && workspace.session(remote.id) != nil)
		#if os(macOS)
			await workspace.resume(remote, fork: false)
			await workspace.resume(remote, fork: true)
			await workspace.takeOver(remote)
		#endif
		#expect(workspace.hostedSessions.isEmpty)
	}

	@Test func statusesAreNeverAskedOfTheStore() async throws {
		let workspace = workspace()
		await workspace.refreshStatuses()
		#expect(store.statusRequests.withLock { $0 } == [["abc"]])
		let remote = try #require(workspace.session("node:studio:abc"))
		#expect(workspace.status(for: remote).phase == .idle && workspace.status(for: remote).owner?.pid == nil)
	}

	@Test func transcriptIsNeverRead() async throws {
		let remote = try #require(workspace().session("node:studio:abc"))
		let model = TranscriptModel(session: remote, store: store)
		await model.load()
		#expect(model.error != nil && model.fold.items.isEmpty)
	}
}
