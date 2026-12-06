import Foundation
import QuadModels
import QuadSessions
import Testing
@testable import QuadLink
@testable import QuadUI

/// A remote session's transcript shown from this node's mirror of it, and transcripts that start mid-way.
@MainActor struct RemoteTranscriptTests {
	static func line(_ type: String, _ uuid: String, parent: String, message: String) -> String {
		#"{"type":"\#(type)","uuid":"\#(uuid)","parentUuid":"\#(parent)","sessionId":"s1","timestamp":"2026-11-30T10:00:00.000Z","isSidechain":false,"message":\#(message)}"#
	}

	static func prompt(_ uuid: String, parent: String, _ text: String) -> String {
		line("user", uuid, parent: parent, message: #"{"role":"user","content":"\#(text)"}"#)
	}

	static func reply(_ uuid: String, parent: String, _ text: String) -> String {
		line("assistant", uuid, parent: parent, message: #"{"id":"m-\#(uuid)","role":"assistant","content":[{"type":"text","text":"\#(text)"}]}"#)
	}

	private func chunk(_ lines: [String], start: Int, firstLine: Int) -> TranscriptChunk {
		TranscriptChunk(ownerNodeID: "studio", sessionID: "s1", startLine: start, firstLine: firstLine, lines: lines.map { Data($0.utf8) })
	}

	@Test func remoteSessionShowsItsMirrorAndUpdates() async throws {
		let directory = FileManager.default.temporaryDirectory.appending(path: "RemoteTranscriptTests-\(UUID().uuidString)")
		defer { try? FileManager.default.removeItem(at: directory) }
		let mirror = TranscriptMirror(directory: directory)
		let key = TranscriptFollowKey(nodeID: "studio", sessionID: "s1")
		// A saved copy that starts at the owner's line 3: its first entry's parent isn't here.
		_ = mirror.append(chunk([Self.prompt("u1", parent: "missing", "Hello from the studio"), Self.reply("a1", parent: "u1", "Hi there")], start: 3, firstLine: 3), to: key)
		let link = NodeLink(nodeInfo: { NodeInfo(id: "here", name: "Here", appVersion: "1.0") }, keys: FixedNodeLinkKey(Data(repeating: 1, count: 32)), mirror: mirror)
		let session = try #require(RemoteSession.summaries(from: [RemoteFixtures.node("studio", sessions: [RemoteFixtures.session("s1")])]).first)
		let model = TranscriptModel(session: session, store: DemoSessionStore(), nodeLink: link)
		let task = Task { await model.load() }

		#expect(await RemoteFixtures.eventually { !model.isLoading && model.followState?.mirror != nil })
		guard case .savedCopy = model.remoteDisplay else { Issue.record("not a saved copy: \(model.remoteDisplay)"); return }
		#expect(await RemoteFixtures.eventually { model.fold.items.first?.kind == .notice("Earlier history isn't loaded") })
		#expect(model.fold.items.contains { $0.kind == .user("Hello from the studio") })
		#expect(model.fold.items.contains { $0.kind == .assistant("Hi there", isStreaming: false) })

		// New lines arrive from the owner: the mirror grows and the transcript rebuilds. (The link isn't connected, so its
		// ack can't go out and the follow stays unreachable; `NodeLinkFollowTests` covers a live follow.)
		link.receive(chunk([Self.prompt("u2", parent: "a1", "And now?"), Self.reply("a2", parent: "u2", "Still here")], start: 5, firstLine: 3))
		#expect(await RemoteFixtures.eventually { model.fold.items.contains { $0.kind == .assistant("Still here", isStreaming: false) } })
		#expect(link.followedTranscripts[key]?.mirror?.nextLine == 7)

		task.cancel()
		#expect(await RemoteFixtures.eventually { link.followedTranscripts.isEmpty })
	}

	@Test func noCopyAndUnreachableFallsBackToStatus() async throws {
		let directory = FileManager.default.temporaryDirectory.appending(path: "RemoteTranscriptTests-\(UUID().uuidString)")
		defer { try? FileManager.default.removeItem(at: directory) }
		let link = NodeLink(nodeInfo: { NodeInfo(id: "here", name: "Here", appVersion: "1.0") }, keys: FixedNodeLinkKey(Data(repeating: 1, count: 32)), mirror: TranscriptMirror(directory: directory))
		let session = try #require(RemoteSession.summaries(from: [RemoteFixtures.node("studio", sessions: [RemoteFixtures.session("s1")])]).first)
		let model = TranscriptModel(session: session, store: DemoSessionStore(), nodeLink: link)
		let task = Task { await model.load() }
		#expect(await RemoteFixtures.eventually { !model.isLoading })
		#expect(model.remoteDisplay == .noCopy)
		task.cancel()
	}

	/// The follow's new state shows only together with its first lines, so the banner never sits over an empty
	/// transcript while they're folded; an owner answering with no lines is live with nothing to show.
	@Test func firstLinesShowWithTheirFollowState() async throws {
		let directory = FileManager.default.temporaryDirectory.appending(path: "RemoteTranscriptTests-\(UUID().uuidString)")
		defer { try? FileManager.default.removeItem(at: directory) }
		let link = NodeLink(nodeInfo: { NodeInfo(id: "here", name: "Here", appVersion: "1.0") }, keys: FixedNodeLinkKey(Data(repeating: 1, count: 32)), mirror: TranscriptMirror(directory: directory))
		let session = try #require(RemoteSession.summaries(from: [RemoteFixtures.node("studio", sessions: [RemoteFixtures.session("s1")])]).first)
		let model = TranscriptModel(session: session, store: DemoSessionStore(), nodeLink: link)
		let task = Task { await model.load() }
		#expect(await RemoteFixtures.eventually { !model.isLoading })

		link.receive(chunk([], start: 0, firstLine: 0))
		#expect(await RemoteFixtures.eventually { model.remoteDisplay == .live })
		#expect(model.fold.items.isEmpty)

		link.receive(chunk([Self.prompt("u1", parent: "none", "Hello"), Self.reply("a1", parent: "u1", "Hi there")], start: 0, firstLine: 0))
		#expect(await RemoteFixtures.eventually { model.followState?.mirror?.nextLine == 2 })
		#expect(model.fold.items.contains { $0.kind == .assistant("Hi there", isStreaming: false) })
		task.cancel()
	}

	/// A transcript that starts mid-way: the first entry's parent and a tool result's call aren't there.
	@Test func midwayTranscriptBuilds() async throws {
		let toolResult = Self.line("user", "r1", parent: "gone", message: #"{"role":"user","content":[{"type":"tool_result","tool_use_id":"toolu_gone","content":"done"}]}"#)
		let lines = [toolResult, Self.reply("a2", parent: "r1", "Finished the build"), Self.prompt("u3", parent: "a2", "Thanks"), Self.reply("a3", parent: "u3", "Anytime")]
		let entries = try lines.map { try JSONLines.decode(TranscriptEntry.self, from: $0) }
		let fold = await TranscriptFold.build(sessionId: "s1", entries: entries, omitsEarlierHistory: true)
		#expect(fold.items.first?.kind == .notice("Earlier history isn't loaded"))
		let orphan = fold.items.compactMap { row -> ToolCall? in if case .tool(let call) = row.kind { call } else { nil } }.first
		#expect(orphan?.result?.text == "done")
		#expect(fold.items.contains { $0.kind == .assistant("Finished the build", isStreaming: false) })
		#expect(fold.items.contains { $0.kind == .user("Thanks") })
		#expect(fold.items.contains { $0.kind == .assistant("Anytime", isStreaming: false) })
	}
}
