import Foundation
import Testing
@testable import QuadModels

struct NodeSnapshotTests {
	static let date = Date(timeIntervalSince1970: 1_800_000_000)

	static var full: NodeSnapshot {
		var session = NodeSession(id: "s1", rawID: "s1", provider: "claude", modified: date, project: "remote:github.com/owner/repo", phase: "inFlight")
		session.title = "Fix the build"
		session.lastPrompt = "fix it"
		session.gitBranch = "main"
		session.costUSD = 1.25
		session.pendingAsk = "Ship it?"
		session.isAutomation = true
		session.cwd = "/Users/me/repo"
		session.waitingReason = "permission prompt"
		session.turnStartedAt = date - 60
		session.lastActivityAt = date - 5
		session.model = "claude-opus"
		session.contextTokens = 42_000
		session.activity = "Bash: Run tests"
		session.subagentCount = 2
		session.backgroundTaskCount = 1
		session.ownerApp = "terminal"
		let project = NodeProject(identity: .remote("github.com/owner/repo"), displayName: "repo", path: "/Users/me/repo")
		return NodeSnapshot(node: NodeInfo(id: "node-1", name: "Studio", appVersion: "1.2"), generatedAt: date, projects: [project], sessions: [session])
	}

	@Test func roundTripsAFullSnapshot() throws {
		let snapshot = Self.full
		let decoded = try NodeSnapshot.decode(snapshot.encoded())
		#expect(decoded == snapshot)
	}

	@Test func equalValuesGiveEqualCompactBytes() throws {
		let bytes = try Self.full.encoded()
		let again = try Self.full.encoded()
		#expect(again == bytes)
		let text = String(decoding: bytes, as: UTF8.self)
		#expect(!text.contains("\n") && !text.contains("\": "))
		#expect(text.hasPrefix(#"{"generatedAt":"2027-01-15T08:00:00Z","node":{"#))
		#expect(text.contains(#""identity":"remote:github.com/owner/repo""#))
	}

	@Test func decodesTolerantly() throws {
		let json = """
		{"node":{"id":"n","future":1},"generatedAt":"2027-01-15T08:00:00Z","extra":[1,2],
		"projects":[{"identity":"folder:Notes"},{"identity":"hologram:xyz","displayName":"X"},{"displayName":"no identity"}],
		"sessions":[
			{"id":"a","modified":"2027-01-15T08:00:00Z","project":"folder:Notes","phase":"dreaming","provider":"gemini","unknown":{"x":true}},
			{"id":"b","modified":"2027-01-15T08:00:00Z","project":"scratch","subagentCount":"lots","costUSD":"free"},
			{"id":"c","project":"scratch"}
		]}
		"""
		let snapshot = try NodeSnapshot.decode(Data(json.utf8))
		#expect(snapshot.version == 1)
		#expect(snapshot.node == NodeInfo(id: "n", name: "", appVersion: ""))
		#expect(snapshot.projects.map(\.identity) == [.folder("Notes"), .other("hologram:xyz")])
		#expect(snapshot.sessions.map(\.id) == ["a", "b"])
		let first = snapshot.sessions[0]
		#expect(first.phase == "dreaming" && first.provider == "gemini" && first.rawID == "a")
		#expect(first.title == nil && first.activity == nil && first.ownerApp == nil && !first.isAutomation)
		let second = snapshot.sessions[1]
		#expect(second.phase == "inactive" && second.provider == "claude" && second.subagentCount == 0 && second.costUSD == nil)
	}

	@Test func encodesTheCurrentVersion() throws {
		#expect(NodeSnapshot.currentVersion == 2)
		let text = String(decoding: try Self.full.encoded(), as: UTF8.self)
		#expect(text.contains(#""version":2"#))
	}

	/// Version 1 (random minted node ids) and a snapshot without a version are ignored; 2 and anything newer are kept.
	@Test func acceptsVersionTwoAndNewer() throws {
		let json = #"{"node":{"id":"n"},"generatedAt":"2027-01-15T08:00:00Z"}"#
		#expect(try NodeSnapshot.decode(Data(json.utf8)).isAccepted == false)
		let accepted = try [1, 2, 3].map { version in
			var snapshot = Self.full
			snapshot.version = version
			return try NodeSnapshot.decode(snapshot.encoded()).isAccepted
		}
		#expect(accepted == [false, true, true])
	}

	/// Listed while connected, or heard from within a day.
	@Test func remoteNodeIsListedForADayUnlessConnected() {
		let now = Self.date
		func remote(_ age: TimeInterval, connected: Bool = false) -> RemoteNode {
			RemoteNode(snapshot: Self.full, receivedAt: now - age, source: .cloud, isConnected: connected)
		}
		#expect(RemoteNode.retention == 86_400)
		#expect(remote(86_400 - 60).isListed(now: now))
		#expect(!remote(86_400 + 60).isListed(now: now))
		#expect(remote(30 * 86_400, connected: true).isListed(now: now))
	}

	@Test func projectIdentityIdsAreASCIIAndParseBack() {
		let identities: [ProjectIdentity] = [.remote("github.com/owner/repo"), .folder("My Notes: ünïcode"), .scratch, .other("future:thing")]
		#expect(identities.map(\.id) == ["remote:github.com/owner/repo", "folder:My%20Notes%3A%20%C3%BCn%C3%AFcode", "scratch", "future:thing"])
		for identity in identities {
			#expect(ProjectIdentity(id: identity.id) == identity)
			#expect(identity.id.allSatisfy { $0.isASCII })
		}
		#expect(ProjectIdentity(id: "no-colon") == .other("no-colon"))
	}
}
