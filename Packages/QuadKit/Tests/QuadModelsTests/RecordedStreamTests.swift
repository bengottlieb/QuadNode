import Foundation
import Testing
@testable import QuadModels

/// Live captures from claude CLI 2.1.332 (haiku, signed in), sanitized. See docs/protocol.md.
struct RecordedStreamTests {
	@Test func decodesRecordedTurnWithoutUnknowns() throws {
		let messages = try Fixtures.streamMessages("stream-turn-recorded")
		let unknownTypes = messages.compactMap { if case .unknown(let type, _) = $0 { type } else { nil } }
		#expect(unknownTypes == ["rate_limit_event"])
		let partials = messages.compactMap { if case .partial(let partial) = $0 { partial.event } else { nil } }
		#expect(!partials.contains { if case .unknown = $0 { true } else { false } })
		#expect(partials.contains(.contentBlockDelta(index: 0, delta: .text("ok"))))
		let initInfo = messages.compactMap { if case .systemInit(let info) = $0 { info } else { nil } }.first
		#expect(initInfo?.sessionId == "684dd72b-92c0-44e3-a8cc-c2598358f614")
		#expect(initInfo?.apiKeySource == "none")
		#expect(initInfo?.permissionMode == "default")
		guard case .result(let result) = messages.last else { Issue.record("expected result last"); return }
		#expect(!result.isError)
		#expect(result.result == "ok")
		#expect(result.terminalReason == "completed")
	}

	@Test func assistantMessagesCarryOneBlockAndArriveBeforeBlockStop() throws {
		let messages = try Fixtures.streamMessages("control-can-use-tool-recorded")
		let assistants = messages.compactMap { if case .assistant(let message) = $0 { message } else { nil } }
		#expect(assistants.count == 3)
		#expect(assistants.allSatisfy { $0.message.content.count == 1 })
		for (offset, message) in messages.enumerated() {
			guard case .assistant = message else { continue }
			guard case .partial(let next) = messages[offset + 1], case .contentBlockStop = next.event else { Issue.record("assistant not followed by content_block_stop"); continue }
		}
	}

	@Test func decodesRecordedPermissionRequest() throws {
		let messages = try Fixtures.streamMessages("control-can-use-tool-recorded")
		let requests = messages.compactMap { if case .controlRequest(let request) = $0 { request } else { nil } }
		guard let request = requests.first, case .canUseTool(let permission) = request.body else { Issue.record("expected can_use_tool"); return }
		#expect(permission.toolName == "Write")
		#expect(permission.displayName == "Write")
		#expect(permission.description == "hello.txt")
		#expect(permission.toolUseId == "toolu_01XwWqS8BXbW4sUkTM5yB9S2")
		#expect(permission.input["file_path"]?.stringValue == "/private/tmp/quadnode-probe/hello.txt")
		#expect(permission.permissionSuggestions.count == 1)
		#expect(permission.title == nil && permission.decisionReason == nil)
		let index = try #require(messages.firstIndex(of: .controlRequest(request)))
		guard case .controlResponse(let reply) = messages[index + 1] else { Issue.record("expected our allow reply next"); return }
		#expect(reply.requestId == request.requestId)
		#expect(reply.payload?["behavior"]?.stringValue == "allow")
		guard case .user(let toolResult) = messages[index + 2] else { Issue.record("expected tool result"); return }
		#expect(toolResult.toolUseResult?["type"]?.stringValue == "create")
	}

	@Test func decodesRecordedThinkingAndSystemNotices() throws {
		let messages = try Fixtures.streamMessages("control-can-use-tool-recorded")
		let subtypes = Set(messages.compactMap { if case .system(let notice) = $0 { notice.subtype } else { nil } })
		#expect(subtypes.isSuperset(of: ["hook_started", "hook_response", "status", "thinking_tokens"]))
		let deltas = messages.compactMap { if case .partial(let partial) = $0, case .contentBlockDelta(_, let delta) = partial.event { delta } else { nil } }
		#expect(deltas.contains(.thinking("")))
		#expect(deltas.contains { if case .signature = $0 { true } else { false } })
	}
}
