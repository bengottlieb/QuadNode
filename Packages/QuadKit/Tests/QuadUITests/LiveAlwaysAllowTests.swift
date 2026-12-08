import Foundation
import Testing
import QuadDriver
import QuadModels
@testable import QuadUI

/// Against the real `claude` CLI (skipped unless signed in): choosing the local-settings "always allow"
/// for a compound command sends one rule per subcommand, and the same command then runs without asking.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["QUADNODE_LIVE_TESTS"] == "1", "set QUADNODE_LIVE_TESTS=1 to run live CLI tests"), .enabled("needs a signed-in claude CLI") { await CLIDriver.authStatus().isSignedIn }, .timeLimit(.minutes(3)))
struct LiveAlwaysAllowTests {
	static let prompt = "Run exactly this one Bash command, unchanged, and nothing else: touch x.txt && ls -l x.txt"

	@Test func compoundAlwaysAllowStopsAsking() async throws {
		let cwd = FileManager.default.temporaryDirectory.appending(path: "quadnode-live-\(UUID().uuidString)")
		try FileManager.default.createDirectory(at: cwd, withIntermediateDirectories: true)
		defer { try? FileManager.default.removeItem(at: cwd) }
		let driver = CLIDriver(configuration: CLIConfiguration(workingDirectory: cwd, model: "haiku", permissionMode: "default", extraArguments: ["--no-session-persistence"]))
		try await driver.start()
		var messages = driver.messages.makeAsyncIterator()

		try await driver.sendUserText(Self.prompt)
		let request = try #require(await Self.nextRequestOrResult(&messages), "expected a permission request")
		guard case .canUseTool(let permission) = request.body else { return }
		let local = try #require(permission.suggestions.first { $0.suggested["destination"]?.stringValue == "localSettings" && $0.suggested["type"]?.stringValue == "addRules" })
		try await driver.respond(to: request, with: .allow(updatedInput: permission.input, updatedPermissions: [local.json]))
		#expect(await Self.nextRequestOrResult(&messages) == nil)

		let settings = try String(contentsOf: cwd.appending(path: ".claude/settings.local.json"), encoding: .utf8)
		#expect(settings.contains("Bash(touch x.txt)") && settings.contains("Bash(ls -l x.txt)"), "\(settings)")

		try await driver.sendUserText("Run that exact same command again, unchanged.")
		var commands: [String] = []
		let second = await Self.nextRequestOrResult(&messages, commands: &commands)
		#expect(second == nil, "asked again: \(String(describing: second))")
		#expect(commands == ["touch x.txt && ls -l x.txt"], "the second turn should run the same command")
		await driver.stop()
	}

	/// Reads until a `can_use_tool` request (returned) or the turn's result (nil).
	static func nextRequestOrResult(_ messages: inout AsyncStream<StreamMessage>.Iterator) async -> ControlRequest? {
		var ignored: [String] = []
		return await nextRequestOrResult(&messages, commands: &ignored)
	}

	/// Same, also collecting the Bash commands the agent ran.
	static func nextRequestOrResult(_ messages: inout AsyncStream<StreamMessage>.Iterator, commands: inout [String]) async -> ControlRequest? {
		while let message = await messages.next() {
			if case .assistant(let hosted) = message {
				for case .toolUse(let use) in hosted.message.content where use.name == "Bash" {
					commands += use.input["command"]?.stringValue.map { [$0] } ?? []
				}
			}
			if case .controlRequest(let request) = message, case .canUseTool = request.body { return request }
			if case .result = message { return nil }
		}
		return nil
	}
}
