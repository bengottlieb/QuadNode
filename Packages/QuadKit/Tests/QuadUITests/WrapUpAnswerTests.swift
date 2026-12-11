#if os(macOS)
	import Foundation
	import Testing
	import QuadModels
	import QuadSessions
	@testable import QuadUI

	private actor RecordingBackend: SessionBackend {
		nonisolated let messages = AsyncStream<StreamMessage> { _ in }
		private(set) var sent: [StdinMessage] = []

		func start() async throws {}
		func send(_ message: StdinMessage) async throws { sent.append(message) }
		func interrupt() async throws {}
		func shutdown() async throws {}
		func exitProblem() async -> String? { nil }
	}

	/// A box's choices on the Mac that has the session: a hosted session takes the label as a prompt; a stored session is
	/// resumed or continued in QuadNode here first; OpenAI sessions, sessions given up and sessions that can't be taken
	/// over keep labels.
	@MainActor struct WrapUpAnswerTests {
		private func demoWorkspace() async -> Workspace {
			let workspace = Workspace(store: DemoSessionStore(), metadata: SessionMetadataStore(entries: DemoFixtures.metadata(now: .now)), projects: DemoFixtures.projects)
			workspace.isGuardInstalled = true
			workspace.checksGuard = false
			await workspace.refresh()
			return workspace
		}

		private func session(_ id: String, in workspace: Workspace) throws -> SessionSummary {
			try #require(workspace.sessions.first { $0.id == id })
		}

		@Test func storedSessionsGetChoicesOnlyWhereContinuingHereIsAllowed() async throws {
			let workspace = await demoWorkspace()
			let resumable = try #require(workspace.wrapUpResponder(for: try session("demo-web", in: workspace)))
			#expect(resumable.isEnabled && resumable.caption == nil)
			let takeOver = try #require(workspace.wrapUpResponder(for: try session("demo-flaky", in: workspace)))
			#expect(takeOver.isEnabled && takeOver.caption == "Your choice continues this session in QuadNode.")
			#expect(workspace.wrapUpResponder(for: try session("demo-live", in: workspace)) == nil, "working in Terminal: blocked")
			let codex = SessionSummary(codexID: "codex-1", modified: .now)
			#expect(workspace.wrapUpResponder(for: codex) == nil)
			workspace.setMovedAway(MovedAway(moveID: UUID(), nodeID: "studio", nodeName: "Studio", state: .moved), for: "demo-web")
			#expect(workspace.wrapUpResponder(for: try session("demo-web", in: workspace)) == nil, "given up to another Mac")
		}

		@Test func choicesAreOffWhileTheSessionOpens() async throws {
			let workspace = await demoWorkspace()
			let flaky = try session("demo-flaky", in: workspace)
			workspace.openingSessionIDs.insert(flaky.id)
			#expect(workspace.wrapUpResponder(for: flaky)?.isEnabled == false)
			await workspace.answerWrapUp(flaky, with: "Yes", takingOver: true)
			#expect(workspace.hostedSessions.isEmpty && workspace.takeOverRefusal == nil, "a second click does nothing")
			#expect(workspace.openingSessionIDs == [flaky.id], "the first click's reservation stays")
		}

		@Test func aRefusedContinuationIsShown() async {
			let workspace = await demoWorkspace()
			let gone = SessionSummary(id: "no-such-session", fileURL: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString), modified: .now)
			await workspace.answerWrapUp(gone, with: "Yes", takingOver: false)
			#expect(workspace.takeOverRefusal == "The session is no longer listed.")
			#expect(workspace.hostedSessions.isEmpty && workspace.openingSessionIDs.isEmpty)
		}

		@Test func aHostedSessionTakesTheLabelAsItsNextPrompt() async throws {
			let hosted = HostedSession(workingDirectory: nil)
			#expect(!hosted.wrapUpResponder.isEnabled, "no process yet")
			let backend = RecordingBackend()
			await hosted.run(backend)
			hosted.draft = "half-typed"
			let responder = hosted.wrapUpResponder
			#expect(responder.isEnabled && responder.caption == nil)
			#expect(responder.send("Ship it") == nil)
			#expect(!hosted.wrapUpResponder.isEnabled, "off while the send is in flight")
			for _ in 0..<200 where await backend.sent.isEmpty { try await Task.sleep(for: .milliseconds(10)) }
			#expect(await backend.sent == [.userText("Ship it")])
			#expect(hosted.draft == "half-typed")
			await hosted.sendTask?.value
			#expect(!hosted.wrapUpResponder.isEnabled, "off while the turn runs")
			hosted.fold.isTurnRunning = false
			#expect(hosted.wrapUpResponder.isEnabled)
			let ask = #"{"type":"control_request","request_id":"r1","request":{"subtype":"can_use_tool","tool_name":"Bash","tool_use_id":"r1","input":{"command":"ls"}}}"#
			hosted.fold.apply(try JSONLines.decode(StreamMessage.self, from: ask))
			#expect(!hosted.wrapUpResponder.isEnabled, "off while an approval waits")
			await hosted.stop()
		}

		@Test func aStoredSessionsRouteSaysWhyItHasNone() async throws {
			let workspace = await demoWorkspace()
			#expect(workspace.nextPromptRoute(for: try session("demo-flaky", in: workspace)).responder != nil)
			guard case .unavailable(let working) = workspace.nextPromptRoute(for: try session("demo-live", in: workspace)) else { Issue.record("blocked"); return }
			#expect(working.hasPrefix("Session is working in"))
			guard case .unavailable(let codex) = workspace.nextPromptRoute(for: SessionSummary(codexID: "codex-1", modified: .now)) else { Issue.record("codex"); return }
			#expect(codex == TakeOverBlocker.historyOnly.message)
			workspace.setMovedAway(MovedAway(moveID: UUID(), nodeID: "studio", nodeName: "Studio", state: .moved), for: "demo-web")
			guard case .unavailable(let moved) = workspace.nextPromptRoute(for: try session("demo-web", in: workspace)) else { Issue.record("moved"); return }
			#expect(moved == "Moved to Studio")
		}
	}
#endif
