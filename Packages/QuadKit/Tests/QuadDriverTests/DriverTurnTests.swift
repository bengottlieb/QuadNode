import Foundation
import Testing
@testable import QuadDriver
import QuadModels

@Suite(.timeLimit(.minutes(1)))
struct DriverTurnTests {
	@Test func fullTurnStreamsDecodedMessagesInOrder() async throws {
		let (driver, reader) = try await FakeCLI.start("turn")
		var messages = reader
		try await driver.sendUserText("Create hello.txt")
		let received = await messages.read { $0.resultText == "Done." }
		let turn = received.filter { message in
			if case .controlResponse = message { return false }
			return message.echoedStdin == nil
		}
		guard case .systemInit(let info) = turn.first else { Issue.record("no system/init first: \(turn.first.debugDescription)"); return }
		#expect(info.sessionId == FakeCLI.sessionId)
		#expect(await driver.sessionId == FakeCLI.sessionId)
		let fixture = try JSONLines.lines(in: Data(contentsOf: FakeCLI.fixtures.appending(path: "stream-turn-synthesized.jsonl")))
		let expected = try fixture.map { try JSONLines.decode(StreamMessage.self, from: $0) }
		#expect(Array(turn.dropFirst()) == Array(expected.dropLast()))
		let user = try FakeCLI.json(#"{"type":"user","message":{"role":"user","content":"Create hello.txt"},"origin":{"kind":"human"}}"#)
		#expect(received.compactMap(\.echoedStdin).contains(user))
		await driver.stop()
		let rest = await messages.readToEnd()
		#expect(rest.contains { if case .unknown(let type, _) = $0 { type == "some_future_event" } else { false } })
		#expect(await driver.termination?.isSuccess == true)
	}

	@Test func malformedLinesBecomeUnknownAndLineSeparatorsDontSplit() async throws {
		let (driver, reader) = try await FakeCLI.start("malformed")
		var messages = reader
		try await driver.sendUserText("go")
		let received = await messages.read(until: \.isResult)
		#expect(received.contains(.unknown(type: "", raw: .string("this is not json"))))
		#expect(received.last?.resultText == "a\u{2028}b")
		await driver.stop()
	}

	@Test func initializeReturnsPayload() async throws {
		let (driver, _) = try await FakeCLI.start("idle")
		let info = try await driver.initialize()
		#expect(info["models"]?.arrayValue?.first?["value"] == .string("haiku"))
		#expect(await driver.initializeInfo == info)
		await driver.stop()
	}

	@Test func launchesWithArgumentsWorkingDirectoryAndScrubbedEnvironment() async throws {
		var configuration = try FakeCLI.configuration("args")
		configuration.model = "haiku"
		configuration.resumeSessionId = "abc"
		let driver = CLIDriver(configuration: configuration)
		#expect(await driver.sessionId == "abc")
		try await driver.start()
		var messages = MessageReader(driver.messages)
		let first = await messages.read { if case .system(let notice) = $0 { notice.subtype == "fake_args" } else { false } }
		guard case .system(let notice) = first.last else { Issue.record("no fake_args"); return }
		#expect(notice.raw["args"]?.stringValue == configuration.arguments.joined(separator: " "))
		#expect(notice.raw["api_key"] == .string(""))
		#expect(notice.raw["cwd"]?.stringValue == configuration.workingDirectory.path)
		await driver.stop()
	}

	@Test func environmentOverridesReachTheChild() async throws {
		let (driver, reader) = try await FakeCLI.start("args", environment: ["ANTHROPIC_API_KEY": "sk-test"])
		var messages = reader
		let first = await messages.read { if case .system(let notice) = $0 { notice.subtype == "fake_args" } else { false } }
		guard case .system(let notice) = first.last else { Issue.record("no fake_args"); return }
		#expect(notice.raw["api_key"] == .string("sk-test"))
		await driver.stop()
	}

	@Test func authStatusParsesCLIOutput() async throws {
		_ = try FakeCLI.configuration("idle")
		let status = await CLIDriver.authStatus(executableURL: FakeCLI.script)
		#expect(status.isSignedIn)
		let missing = await CLIDriver.authStatus(executableURL: URL(filePath: "/nonexistent/claude"))
		#expect(missing == .unavailable(reason: "The claude CLI wasn't found."))
	}
}
