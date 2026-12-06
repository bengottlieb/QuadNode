import Foundation
import Testing
@testable import QuadModels

/// The control wire values (docs/protocol.md §7): live state, commands and results.
struct SessionControlWireTests {
	private func request(command: String) throws -> PermissionRequest {
		let json = #"{"subtype":"can_use_tool","tool_name":"Bash","tool_use_id":"toolu_1","input":{"command":"\#(command)","description":"Run it"},"title":"Run a command?"}"#
		return try JSONDecoder().decode(PermissionRequest.self, from: Data(json.utf8))
	}

	@Test func liveStateRoundTrips() throws {
		let approval = SessionLiveState.Approval(requestID: "r1", request: try request(command: "ls -la /tmp"))
		let state = SessionLiveState(ownerNodeID: "owner", sessionID: "s1", reason: nil, isTurnRunning: true, approvals: [approval])
		let decoded = try SessionLiveState.decode(state.encoded())
		#expect(decoded == state)
		#expect(decoded.canControl)
		#expect(decoded.approvals[0].request.toolName == "Bash")
		#expect(decoded.approvals[0].request.input["command"]?.stringValue == "ls -la /tmp")
		let blocked = SessionLiveState(ownerNodeID: "owner", sessionID: "s1", reason: .controlOff)
		#expect(try SessionLiveState.decode(blocked.encoded()) == blocked)
	}

	@Test func liveStateDecodesTolerantly() throws {
		let json = #"{"ownerNodeID":"o","sessionID":"s","canControl":false,"reason":"someNewReason","extra":1,"approvals":[{"requestID":"r1"},{"requestID":"r2","request":{"tool_name":"Read","input":{}}}]}"#
		let state = try SessionLiveState.decode(Data(json.utf8))
		#expect(state.reason == SessionControlReason(rawValue: "someNewReason"))
		#expect(state.approvals.map(\.requestID) == ["r2"])
		let bare = try SessionLiveState.decode(Data(#"{"ownerNodeID":"o","sessionID":"s"}"#.utf8))
		#expect(!bare.canControl)
		#expect(!bare.isTurnRunning)
	}

	@Test func oversizedApprovalInputIsTruncated() throws {
		let huge = String(repeating: "x", count: 3_000_000)
		let state = SessionLiveState(ownerNodeID: "o", sessionID: "s", reason: nil, approvals: [SessionLiveState.Approval(requestID: "r1", request: try request(command: huge))])
		let fitted = state.truncatingStrings(longerThan: 1_000)
		let data = try fitted.encoded()
		#expect(data.count < 4_000)
		let decoded = try SessionLiveState.decode(data)
		#expect(decoded.approvals[0].request.toolName == "Bash")
		#expect(decoded.approvals[0].request.input["command"]?.stringValue?.contains("[truncated ") == true)
		#expect(decoded.approvals[0].request.input["description"]?.stringValue == "Run it")
	}

	@Test func commandsRoundTrip() throws {
		let kinds: [SessionCommand.Kind] = [
			.prompt(text: "Run the tests"),
			.decision(requestID: "r1", decision: .allow(updatedInput: nil)),
			.decision(requestID: "r1", decision: .deny(message: "Not now", interrupt: true)),
			.decision(requestID: "r1", decision: .allow(updatedInput: nil, updatedPermissions: [.object(["type": .string("addRules")])])),
			.interrupt,
		]
		for kind in kinds {
			let command = SessionCommand(senderNodeID: "f", ownerNodeID: "o", sessionID: "s1", sentAt: Date(timeIntervalSince1970: 1_800_000_000), kind: kind)
			#expect(try SessionCommand.decode(command.encoded()) == command)
		}
	}

	@Test func unknownCommandKindDecodes() throws {
		let id = UUID()
		let json = #"{"id":"\#(id.uuidString)","senderNodeID":"f","ownerNodeID":"o","sessionID":"s","sentAt":"2026-12-01T10:00:00Z","kind":"takeOver","extra":true}"#
		let command = try SessionCommand.decode(Data(json.utf8))
		#expect(command.id == id)
		#expect(command.kind == .unknown("takeOver"))
		let oddDecision = json.replacingOccurrences(of: #""kind":"takeOver""#, with: #""kind":"decision","requestID":"r","decision":{"behavior":"allowForever"}"#)
		#expect(try SessionCommand.decode(Data(oddDecision.utf8)).kind == .unknown("decision"))
		let undated = try SessionCommand.decode(Data(#"{"id":"\#(id.uuidString)","senderNodeID":"f","ownerNodeID":"o","sessionID":"s"}"#.utf8))
		#expect(undated.sentAt == .distantPast)
		#expect(undated.kind == .unknown(""))
	}

	@Test func resultsRoundTripAndDecodeTolerantly() throws {
		let done = SessionCommandResult(commandID: UUID(), sessionID: "s", outcome: .done)
		#expect(try SessionCommandResult.decode(done.encoded()) == done)
		let rejected = SessionCommandResult(commandID: UUID(), sessionID: "s", outcome: .rejected(.notWaiting, detail: "gone"))
		#expect(try SessionCommandResult.decode(rejected.encoded()) == rejected)
		let id = UUID()
		let newer = try SessionCommandResult.decode(Data(#"{"commandID":"\#(id.uuidString)","sessionID":"s","status":"rejected","reason":"quotaExceeded","more":1}"#.utf8))
		#expect(newer.outcome == .rejected(SessionControlReason(rawValue: "quotaExceeded"), detail: nil))
		let queued = try SessionCommandResult.decode(Data(#"{"commandID":"\#(id.uuidString)","status":"queued"}"#.utf8))
		#expect(queued.outcome == .rejected(SessionControlReason(rawValue: "queued"), detail: nil))
	}
}
