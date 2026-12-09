import Foundation
import Testing
@testable import QuadModels

struct ControlProtocolTests {
	@Test func decodesCanUseToolRequests() throws {
		let messages = try Fixtures.streamMessages("control-can-use-tool-synthesized")
		guard case .controlRequest(let request) = messages[0], case .canUseTool(let permission) = request.body else { Issue.record("expected can_use_tool"); return }
		#expect(request.requestId == "0f1e2d3c-aaaa-4bbb-8ccc-000000000001")
		#expect(permission.toolName == "Write")
		#expect(permission.toolUseId == "toolu_01SYNTHWRITE")
		#expect(permission.permissionSuggestions.count == 1)
		#expect(permission.payload == .write(filePath: "/private/tmp/quadnode-probe/hello.txt", content: "hi\n"))
		guard case .controlRequest(let bash) = messages[1], case .canUseTool(let bashPermission) = bash.body else { Issue.record("expected can_use_tool"); return }
		#expect(bashPermission.agentId == "a4202c530db34862a")
		#expect(bashPermission.blockedPath != nil)
		#expect(messages[2] == .controlCancelRequest(requestId: "0f1e2d3c-aaaa-4bbb-8ccc-000000000002"))
		guard case .controlRequest(let other) = messages[3], case .unknown(let subtype, _) = other.body else { Issue.record("expected unknown request"); return }
		#expect(subtype == "some_new_subtype")
		#expect(messages[4] == .keepAlive)
	}

	@Test func decodesLiveControlResponses() throws {
		let responses = try Fixtures.streamMessages("control-handshake-probe").compactMap { if case .controlResponse(let response) = $0 { response } else { nil } }
		#expect(responses.count == 3)
		#expect(responses[0].requestId == "req_int_1")
		#expect(responses[0].isSuccess)
		#expect(responses[1].payload?["pid"]?.intValue != nil)
		#expect(responses[1].payload?["commands"]?.arrayValue?.isEmpty == false)
		#expect(!responses[2].isSuccess)
		#expect(responses[2].error == "Unsupported control request subtype: no_such_thing")
	}

	@Test func encodesStdinMessages() throws {
		#expect(try line(.userText("hi")) == #"{"message":{"content":"hi","role":"user"},"origin":{"kind":"human"},"type":"user"}"#)
		#expect(try line(.controlRequest(requestId: "r1", .initialize)) == #"{"request":{"promptSuggestions":true,"subtype":"initialize"},"request_id":"r1","type":"control_request"}"#)
		#expect(try line(.controlRequest(requestId: "r2", .interrupt)) == #"{"request":{"subtype":"interrupt"},"request_id":"r2","type":"control_request"}"#)
		#expect(try line(.errorResponse(requestId: "r3", message: "nope")) == #"{"response":{"error":"nope","request_id":"r3","subtype":"error"},"type":"control_response"}"#)
	}

	@Test func encodesPermissionDecisions() throws {
		let allow = StdinMessage.permissionResponse(requestId: "r4", decision: .allow(updatedInput: .object(["command": .string("ls")])))
		#expect(try line(allow) == #"{"response":{"request_id":"r4","response":{"behavior":"allow","updatedInput":{"command":"ls"}},"subtype":"success"},"type":"control_response"}"#)
		let rule = JSONValue.object(["type": .string("addRules"), "rules": .array([.object(["toolName": .string("Bash"), "ruleContent": .string("echo quadnode-e2e")])]), "behavior": .string("allow"), "destination": .string("localSettings")])
		let always = StdinMessage.permissionResponse(requestId: "r6", decision: .allow(updatedInput: .object(["command": .string("echo quadnode-e2e")]), updatedPermissions: [rule]))
		#expect(try line(always) == #"{"response":{"request_id":"r6","response":{"behavior":"allow","updatedInput":{"command":"echo quadnode-e2e"},"updatedPermissions":[{"behavior":"allow","destination":"localSettings","rules":[{"ruleContent":"echo quadnode-e2e","toolName":"Bash"}],"type":"addRules"}]},"subtype":"success"},"type":"control_response"}"#)
		let deny = StdinMessage.permissionResponse(requestId: "r5", decision: .deny(message: "No thanks", interrupt: true))
		#expect(try line(deny) == #"{"response":{"request_id":"r5","response":{"behavior":"deny","interrupt":true,"message":"No thanks"},"subtype":"success"},"type":"control_response"}"#)
	}

	@Test func encodedLinesEndWithNewline() throws {
		#expect(try JSONLines.encode(StdinMessage.userText("x")).last == UInt8(ascii: "\n"))
	}

	private func line(_ message: StdinMessage) throws -> String {
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
		return String(decoding: try encoder.encode(message), as: UTF8.self)
	}
}
