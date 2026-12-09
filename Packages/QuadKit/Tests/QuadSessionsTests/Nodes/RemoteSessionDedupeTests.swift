import Foundation
import QuadModels
import Testing
@testable import QuadSessions

/// A session two other Macs list (a leftover test instance, a stale copy) is listed once: from the connected node,
/// else from the one heard from last.
struct RemoteSessionDedupeTests {
	private func listed(_ nodes: [RemoteNode]) -> [String] {
		RemoteSession.summaries(from: nodes, now: Sample.now).map(\.id).sorted()
	}

	@Test func connectedWinsOverFresherButDisconnected() {
		let connected = RemoteSample.node("real", sessions: [RemoteSample.session("codex:abc")], connected: true, receivedAt: Sample.now - 3600)
		let fresher = RemoteSample.node("leftover", sessions: [RemoteSample.session("codex:abc")], connected: false, receivedAt: Sample.now - 60)
		#expect(listed([fresher, connected]) == ["node:real:codex:abc"])
		#expect(listed([connected, fresher]) == ["node:real:codex:abc"])
	}

	@Test func freshestWinsAmongDisconnected() {
		let older = RemoteSample.node("older", sessions: [RemoteSample.session("abc")], connected: false, receivedAt: Sample.now - 17 * 3600)
		let newer = RemoteSample.node("newer", sessions: [RemoteSample.session("abc")], connected: false, receivedAt: Sample.now - 600)
		#expect(listed([older, newer]) == ["node:newer:abc"])
		#expect(listed([newer, older]) == ["node:newer:abc"])
	}

	@Test func distinctSessionsAreUntouched() {
		let studio = RemoteSample.node("studio", sessions: [RemoteSample.session("a"), RemoteSample.session("shared")], connected: true)
		let laptop = RemoteSample.node("laptop", sessions: [RemoteSample.session("b"), RemoteSample.session("shared")], connected: false, receivedAt: Sample.now - 60)
		#expect(listed([studio, laptop]) == ["node:laptop:b", "node:studio:a", "node:studio:shared"])
	}

	/// A node past retention never wins a session, even over nothing: it isn't listed at all.
	@Test func aNodePastRetentionNeverListsIt() {
		let stale = RemoteSample.node("stale", sessions: [RemoteSample.session("abc")], connected: false, receivedAt: Sample.now - RemoteNode.retention - 60)
		let recent = RemoteSample.node("recent", sessions: [RemoteSample.session("abc")], connected: false, receivedAt: Sample.now - RemoteNode.retention + 60)
		#expect(listed([stale, recent]) == ["node:recent:abc"])
	}
}
