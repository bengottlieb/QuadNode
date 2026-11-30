import Foundation
import Testing
@testable import QuadModels

struct StreamDecodingTests {
	@Test func decodesLiveUnauthenticatedProbe() throws {
		let messages = try Fixtures.streamMessages("stream-probe-unauthenticated")
		#expect(messages.count == 12)
		let initInfo = messages.compactMap { if case .systemInit(let info) = $0 { info } else { nil } }.first
		#expect(initInfo?.sessionId == "5e32cc5e-0f7c-4429-b04e-c8832ec258ed")
		#expect(initInfo?.apiKeySource == "ANTHROPIC_API_KEY")
		#expect(initInfo?.tools.contains("Bash") == true)
		#expect(messages.filter { if case .system(let notice) = $0 { notice.subtype.hasPrefix("hook_") } else { false } }.count == 8)
		guard case .assistant(let assistant) = messages[10], case .result(let result) = messages[11] else { Issue.record("expected assistant + result"); return }
		#expect(assistant.isAPIErrorMessage)
		#expect(assistant.error == "authentication_failed")
		#expect(result.subtype == "success")
		#expect(result.isError)
	}

	@Test func decodesPartialsAndMessages() throws {
		let messages = try Fixtures.streamMessages("stream-turn-synthesized")
		let deltas = messages.compactMap { if case .partial(let partial) = $0, case .contentBlockDelta(_, let delta) = partial.event { delta } else { nil } }
		#expect(deltas.contains(.text("Creating ")))
		#expect(deltas.contains(.thinking("The user wants a file.")))
		let json = deltas.compactMap { if case .inputJSON(let fragment) = $0 { fragment } else { nil } }.joined()
		let input = try JSONLines.decode(JSONValue.self, from: json)
		#expect(input["content"]?.stringValue == "hi\n")
		#expect(messages.contains { if case .partial(let partial) = $0, case .messageDelta(let stop, _) = partial.event { stop == "tool_use" } else { false } })
		guard case .user(let user) = messages[19] else { Issue.record("expected user"); return }
		#expect(user.toolUseResult?["type"]?.stringValue == "create")
		guard case .result(let result) = messages[21] else { Issue.record("expected result"); return }
		#expect(!result.isError)
		#expect(result.numTurns == 2)
		guard case .unknown(let type, _) = messages[22] else { Issue.record("expected unknown"); return }
		#expect(type == "some_future_event")
	}

	@Test func malformedKnownTypeFallsBackToUnknown() throws {
		let message = try JSONLines.decode(StreamMessage.self, from: #"{"type":"control_request","request":{"subtype":"can_use_tool"}}"#)
		guard case .unknown(let type, _) = message else { Issue.record("expected unknown"); return }
		#expect(type == "control_request")
	}
}
