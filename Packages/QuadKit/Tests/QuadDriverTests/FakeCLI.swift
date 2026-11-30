import Foundation
import Testing
@testable import QuadDriver
import QuadModels

/// Launches `FakeCLI/fake-claude.sh` (see its header) through a real `CLIDriver`.
enum FakeCLI {
	static let testsDirectory = URL(filePath: #filePath).deletingLastPathComponent()
	static var script: URL { testsDirectory.appending(path: "FakeCLI/fake-claude.sh") }
	static var fixtures: URL { testsDirectory.deletingLastPathComponent().appending(path: "QuadModelsTests/Fixtures") }
	static let sessionId = "5a559fd9-0fe3-4f67-8f37-beab2ee8bfb4"

	static func configuration(_ scenario: String, environment: [String: String] = [:]) throws -> CLIConfiguration {
		try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
		let overrides = ["FAKE_SCENARIO": scenario, "FAKE_FIXTURES": fixtures.path].merging(environment) { $1 }
		return CLIConfiguration(workingDirectory: try temporaryDirectory(), executableURL: script, environmentOverrides: overrides)
	}

	static func start(_ scenario: String, environment: [String: String] = [:]) async throws -> (CLIDriver, MessageReader) {
		let driver = CLIDriver(configuration: try configuration(scenario, environment: environment))
		try await driver.start()
		return (driver, MessageReader(driver.messages))
	}

	static func temporaryDirectory() throws -> URL {
		let url = FileManager.default.temporaryDirectory.appending(path: "QuadDriverTests-\(UUID().uuidString)")
		try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
		return url
	}

	static func json(_ text: String) throws -> JSONValue {
		try JSONLines.decode(JSONValue.self, from: text)
	}
}

/// Reads one driver's `messages` across several awaits.
struct MessageReader {
	var iterator: AsyncStream<StreamMessage>.Iterator

	init(_ stream: AsyncStream<StreamMessage>) { iterator = stream.makeAsyncIterator() }

	/// Messages up to and including the first that matches; all remaining ones if none does.
	mutating func read(until predicate: (StreamMessage) -> Bool) async -> [StreamMessage] {
		var messages: [StreamMessage] = []
		while let message = await iterator.next() {
			messages.append(message)
			if predicate(message) { break }
		}
		return messages
	}

	mutating func readToEnd() async -> [StreamMessage] { await read { _ in false } }
}

extension StreamMessage {
	/// A stdin line the fake CLI echoed back, as JSON.
	var echoedStdin: JSONValue? {
		guard case .system(let notice) = self, notice.subtype == "fake_stdin" else { return nil }
		return notice.raw["line"]
	}

	var isResult: Bool {
		if case .result = self { return true }
		return false
	}

	var resultText: String? {
		if case .result(let result) = self { return result.result }
		return nil
	}

	var permissionRequest: ControlRequest? {
		if case .controlRequest(let request) = self, case .canUseTool = request.body { return request }
		return nil
	}
}
