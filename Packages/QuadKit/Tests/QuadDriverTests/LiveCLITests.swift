import Foundation
import Testing
@testable import QuadDriver
import QuadModels

/// Runs against the real `claude` CLI; skipped unless `claude auth status` reports signed in.
/// Uses haiku and `--no-session-persistence` so nothing is written to `~/.claude/projects`.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["QUADNODE_LIVE_TESTS"] == "1", "set QUADNODE_LIVE_TESTS=1 to run live CLI tests"), .enabled("needs a signed-in claude CLI") { await CLIDriver.authStatus().isSignedIn }, .timeLimit(.minutes(2)))
struct LiveCLITests {
	func start() async throws -> (CLIDriver, MessageReader, URL) {
		let cwd = try FakeCLI.temporaryDirectory()
		let configuration = CLIConfiguration(workingDirectory: cwd, model: "haiku", permissionMode: "default", extraArguments: ["--no-session-persistence"])
		let driver = CLIDriver(configuration: configuration)
		try await driver.start()
		return (driver, MessageReader(driver.messages), cwd)
	}

	@Test func haikuTurn() async throws {
		let (driver, reader, _) = try await start()
		var messages = reader
		try await driver.sendUserText("Reply with just: ok")
		let received = await messages.read(until: \.isResult)
		guard case .result(let result) = received.last else { Issue.record("no result; stderr: \(await driver.stderrText)"); return }
		#expect(!result.isError)
		#expect(received.contains { if case .assistant = $0 { true } else { false } })
		#expect(await driver.sessionId != nil)
		#expect(await driver.initializeInfo?["models"] != nil)
		await driver.stop()
		_ = await messages.readToEnd()
		#expect(await driver.termination?.isSuccess == true)
	}

	@Test func permissionRequestAllowed() async throws {
		let (driver, reader, cwd) = try await start()
		var messages = reader
		try await driver.sendUserText("Use the Write tool to create hello.txt in the current directory containing: hi")
		let request = try #require(await messages.read { $0.permissionRequest != nil || $0.isResult }.last?.permissionRequest)
		guard case .canUseTool(let permission) = request.body else { return }
		#expect(permission.toolName == "Write")
		try await driver.respond(to: request, with: .allow(updatedInput: permission.input))
		guard case .result(let result) = await messages.read(until: \.isResult).last else { Issue.record("no result"); return }
		#expect(!result.isError)
		#expect(FileManager.default.fileExists(atPath: cwd.appending(path: "hello.txt").path))
		await driver.stop()
	}
}
