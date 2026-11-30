import Foundation
import Testing
@testable import QuadDriver
import QuadModels

@Suite(.timeLimit(.minutes(1)))
struct DriverControlTests {
	static let writeRequestId = "0f1e2d3c-aaaa-4bbb-8ccc-000000000001"

	@Test func allowWritesControlResponseWithUpdatedInput() async throws {
		let (driver, reader) = try await FakeCLI.start("permission")
		var messages = reader
		try await driver.sendUserText("go")
		let request = try #require(await messages.read { $0.permissionRequest != nil }.last?.permissionRequest)
		guard case .canUseTool(let permission) = request.body else { return }
		try await driver.respond(to: request, with: .allow(updatedInput: permission.input))
		let received = await messages.read(until: \.isResult)
		#expect(received.last?.resultText == "allowed")
		let expected = try FakeCLI.json(#"{"type":"control_response","response":{"subtype":"success","request_id":"0f1e2d3c-aaaa-4bbb-8ccc-000000000001","response":{"behavior":"allow","updatedInput":{"file_path":"/private/tmp/quadnode-probe/hello.txt","content":"hi\n"}}}}"#)
		#expect(received.compactMap(\.echoedStdin).contains(expected))
		await driver.stop()
	}

	@Test func denyWritesMessageAndInterruptFlag() async throws {
		let (driver, reader) = try await FakeCLI.start("permission")
		var messages = reader
		try await driver.sendUserText("go")
		let request = try #require(await messages.read { $0.permissionRequest != nil }.last?.permissionRequest)
		try await driver.respond(to: request, with: .deny(message: "No thanks", interrupt: true))
		try await driver.respond(to: request, with: .deny(message: "answered twice"))
		let received = await messages.read(until: \.isResult)
		#expect(received.last?.resultText == "denied")
		let expected = try FakeCLI.json(#"{"type":"control_response","response":{"subtype":"success","request_id":"0f1e2d3c-aaaa-4bbb-8ccc-000000000001","response":{"behavior":"deny","message":"No thanks","interrupt":true}}}"#)
		await driver.stop()
		let echoes = (received + (await messages.readToEnd())).compactMap(\.echoedStdin)
		#expect(echoes.filter { $0["type"] == .string("control_response") } == [expected])
	}

	@Test func interruptRoundTrips() async throws {
		let (driver, reader) = try await FakeCLI.start("idle")
		var messages = reader
		try await driver.interrupt()
		let received = await messages.read(until: \.isResult)
		#expect(received.last?.resultText == "interrupted")
		let interrupt = received.compactMap(\.echoedStdin).first { $0["request"]?["subtype"] == .string("interrupt") }
		#expect(interrupt?["type"] == .string("control_request"))
		#expect(interrupt?["request_id"]?.stringValue?.isEmpty == false)
		await driver.stop()
	}

	@Test func cancelRequestIsSurfacedAndLateAnswerIsDropped() async throws {
		let (driver, reader) = try await FakeCLI.start("cancel")
		var messages = reader
		try await driver.sendUserText("go")
		let received = await messages.read { if case .controlCancelRequest = $0 { true } else { false } }
		let request = try #require(received.compactMap(\.permissionRequest).first)
		#expect(received.last == .controlCancelRequest(requestId: request.requestId))
		try await driver.respond(to: request, with: .allow(updatedInput: nil))
		await driver.stop()
		let echoes = (received + (await messages.readToEnd())).compactMap(\.echoedStdin)
		#expect(!echoes.contains { $0["type"] == .string("control_response") })
	}

	@Test func unknownIncomingSubtypeGetsErrorReply() async throws {
		let (driver, reader) = try await FakeCLI.start("unknown")
		var messages = reader
		try await driver.sendUserText("go")
		let received = await messages.read(until: \.isResult)
		#expect(received.last?.resultText == "error-received")
		let expected = try FakeCLI.json(#"{"type":"control_response","response":{"subtype":"error","request_id":"0f1e2d3c-aaaa-4bbb-8ccc-000000000003","error":"Unsupported control request subtype: some_new_subtype"}}"#)
		#expect(received.compactMap(\.echoedStdin).contains(expected))
		await driver.stop()
	}
}
