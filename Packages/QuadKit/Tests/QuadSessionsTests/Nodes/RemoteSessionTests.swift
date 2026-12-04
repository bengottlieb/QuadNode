import Foundation
import QuadModels
import Testing
@testable import QuadSessions

/// Other nodes' sessions as listed summaries: ids, read-only, retention, their project group, and never republished.
struct RemoteSessionTests {
	@Test func summaryIsPrefixedReadOnlyAndKeepsItsAgent() throws {
		var published = RemoteSample.session("abc", provider: "codex")
		published.id = "codex:abc"
		published.pendingAsk = "Ship?"
		let summary = RemoteSample.summary(published)
		#expect(summary.id == "node:studio:codex:abc" && summary.rawID == "abc")
		#expect(summary.provider == .remote && summary.isRemote && summary.isReadOnly)
		#expect(summary.remote?.agent == .codex && summary.remote?.nodeName == "Studio")
		#expect(summary.title == "Remote abc" && summary.modified == Sample.now)
		#expect(summary.cwd == nil && summary.fileURL == nil && summary.owner == nil && summary.pendingAsk == nil)
		#expect(summary.remote?.session.cwd == "/Users/them/App" && summary.remote?.session.pendingAsk == "Ship?")
		#expect(RemoteSample.summary(RemoteSample.session("x", provider: "gemini")).remote?.agent == nil)
		#expect(RemoteSample.summary(RemoteSample.session("x", provider: "remote")).remote?.agent == nil)
	}

	@Test func doesNotCollideWithALocalSessionOrTheSameSessionOnAnotherNode() {
		let local = Sample.session("abc")
		let here = RemoteSession.summaries(from: [RemoteSample.node(sessions: [RemoteSample.session("abc")])], now: Sample.now)[0]
		let there = RemoteSession.summaries(from: [RemoteSample.node("laptop", sessions: [RemoteSample.session("abc")])], now: Sample.now)[0]
		#expect(Set([local.id, here.id, there.id]).count == 3)
		#expect(Set([local.rawID, here.rawID, there.rawID]) == ["abc"])
	}

	@Test func dropsNodesNotSeenForAWeekUnlessConnected() {
		let week = RemoteSession.nodeRetention
		#expect(week == 7 * 86_400)
		let nodes = [
			RemoteSample.node("recent", sessions: [RemoteSample.session("a")], connected: false, receivedAt: Sample.now - week + 60),
			RemoteSample.node("old", sessions: [RemoteSample.session("b")], connected: false, receivedAt: Sample.now - week - 60),
			RemoteSample.node("quiet", sessions: [RemoteSample.session("c")], connected: true, receivedAt: Sample.now - week - 60),
		]
		#expect(RemoteSession.summaries(from: nodes, now: Sample.now).map(\.id).sorted() == ["node:quiet:c", "node:recent:a"])
	}

	@Test func projectGroupForAProjectOnlyOtherNodesHave() throws {
		let notes = NodeProject(identity: .folder("Notes"), displayName: "Notes", path: "/Users/them/Notes")
		let node = RemoteSample.node(sessions: [RemoteSample.session("a"), RemoteSample.session("b", project: notes.id), RemoteSample.session("c", project: "scratch"), RemoteSample.session("d", project: "remote:github.com/owner/lib")], projects: [RemoteSample.app, notes])
		let keys = RemoteSession.summaries(from: [node], now: Sample.now).compactMap(\.remote?.projectKey)
		#expect(keys.map(\.id) == ["remote-project:remote:github.com/owner/app", "remote-project:folder:Notes", "scratch:", "remote-project:remote:github.com/owner/lib"])
		#expect(keys.map(\.displayName) == ["App", "Notes", "Scratch", "lib"])
		#expect(keys.map(\.kind) == [.repo, .folder, .scratch, .repo])
		#expect(keys.map(\.help) == ["github.com/owner/app", "Notes", "", "github.com/owner/lib"])
		#expect(ProjectKey.repo("/Users/me/App").help == "/Users/me/App")
	}

	@Test func otherNodesSessionsAreNeverPublished() {
		let remote = RemoteSample.summary(RemoteSample.session("echo", phase: .inFlight))
		let snapshot = NodeSnapshot(node: NodeInfo(id: "here", name: "Here", appVersion: "1"), sessions: [Sample.session("local"), remote], status: { _ in SessionProcessStatus(phase: .inactive) }, project: { (Sample.project($0), .folder("App")) }, now: Sample.now)
		#expect(!NodeSnapshot.isPublished(remote))
		#expect(snapshot.sessions.map(\.id) == ["local"])
		#expect(!snapshot.sessions.contains { $0.provider == SessionProvider.remote.rawValue })
	}
}
