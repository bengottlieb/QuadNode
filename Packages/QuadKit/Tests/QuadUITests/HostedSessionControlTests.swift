import Foundation
import QuadLink
import QuadModels
import Testing
@testable import QuadUI

/// Records what a hosted session sends to its agent.
private actor RecordingBackend: SessionBackend {
	nonisolated let messages = AsyncStream<StreamMessage> { _ in }
	private(set) var sent: [StdinMessage] = []
	private(set) var interrupts = 0

	func start() async throws {}
	func send(_ message: StdinMessage) async throws { sent.append(message) }
	func interrupt() async throws { interrupts += 1 }
	func shutdown() async throws {}
	func exitProblem() async -> String? { nil }
}

/// A hosted session as other nodes control it (`ControllableSession`, docs/protocol.md §7): through the same paths as
/// the local composer and approval card, leaving the local draft alone.
@MainActor struct HostedSessionControlTests {
	private func running() async -> (HostedSession, RecordingBackend) {
		let hosted = HostedSession(workingDirectory: nil)
		let backend = RecordingBackend()
		await hosted.run(backend)
		return (hosted, backend)
	}

	private func ask(_ id: String, in hosted: HostedSession) throws {
		let line = #"{"type":"control_request","request_id":"\#(id)","request":{"subtype":"can_use_tool","tool_name":"Bash","tool_use_id":"\#(id)","input":{"command":"echo \#(id)"}}}"#
		hosted.fold.apply(try JSONLines.decode(StreamMessage.self, from: line))
	}

	private func eventually(_ condition: () async -> Bool) async -> Bool {
		for _ in 0..<200 where !(await condition()) { try? await Task.sleep(for: .milliseconds(10)) }
		return await condition()
	}

	@Test func promptReachesTheAgentAndLeavesTheDraftAlone() async throws {
		let (hosted, backend) = await running()
		hosted.draft = "half-typed local prompt"
		#expect(hosted.sendPrompt("  Run the tests\n"))
		// A second prompt while the first is still being sent is refused.
		#expect(!hosted.sendPrompt("again"))
		#expect(await eventually { await backend.sent == [.userText("Run the tests")] })
		#expect(await eventually { hosted.fold.items.contains { $0.kind == .user("Run the tests") } })
		#expect(hosted.draft == "half-typed local prompt")
		#expect(!hosted.sendPrompt(" "))
		await hosted.stop()
	}

	@Test func answeringTheFirstApprovalResolvesIt() async throws {
		let (hosted, backend) = await running()
		try ask("first", in: hosted)
		try ask("second", in: hosted)
		#expect(hosted.controlApprovals.map(\.requestID) == ["first", "second"])
		#expect(!hosted.answerApproval("second", with: .deny(message: "no")))
		#expect(hosted.answerApproval("first", with: .deny(message: "no")))
		#expect(hosted.controlApprovals.map(\.requestID) == ["second"])
		#expect(await eventually { await backend.sent == [.permissionResponse(requestId: "first", decision: .deny(message: "no"))] })
		await hosted.stop()
	}

	@Test func workspaceHandsTheLinkItsHostedSessions() async throws {
		let link = NodeLink(nodeInfo: { NodeInfo(id: "here", name: "Here", appVersion: "1.0") }, keys: FixedNodeLinkKey(Data(repeating: 1, count: 32)))
		let workspace = Workspace(store: DemoSessionStore(), nodeLink: link)
		let hosted = HostedSession(workingDirectory: nil, resumedSessionId: "s1")
		workspace.add(hosted, select: false)
		#expect(link.controllableSession?("s1") === hosted)
		#expect(link.controllableSession?("s2") == nil)
	}
}
