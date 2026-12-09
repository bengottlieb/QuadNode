import Foundation
import Testing
@testable import QuadDriver
import QuadModels

/// `--worktree` against the real `claude` CLI in QuadNode's launch mode (`-p`, stream-json): the CLI makes
/// `<repo>/.claude/worktrees/<name>` on branch `worktree-<name>` and runs the session there. Skipped like `LiveCLITests`.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["QUADNODE_LIVE_TESTS"] == "1", "set QUADNODE_LIVE_TESTS=1 to run live CLI tests"), .enabled("needs a signed-in claude CLI") { await CLIDriver.authStatus().isSignedIn }, .timeLimit(.minutes(2)))
struct LiveWorktreeTests {
	@Test func sessionRunsInANewWorktree() async throws {
		let repo = try FakeCLI.temporaryDirectory()
		defer { try? FileManager.default.removeItem(at: repo) }
		try git(in: repo, "init", "-q", "-b", "main")
		try Data("hi\n".utf8).write(to: repo.appending(path: "a.txt"))
		try git(in: repo, "add", "a.txt")
		try git(in: repo, "-c", "user.name=t", "-c", "user.email=t@t", "commit", "-qm", "init")
		let configuration = CLIConfiguration(workingDirectory: repo, model: "haiku", permissionMode: "default", worktree: "live/probe", extraArguments: ["--no-session-persistence"])
		let driver = CLIDriver(configuration: configuration)
		try await driver.start()
		var messages = MessageReader(driver.messages)
		try await driver.sendUserText("Reply with just: ok")
		let received = await messages.read(until: \.isResult)
		let cwd = received.compactMap { if case .systemInit(let info) = $0 { info.cwd } else { nil } }.first
		let worktree = repo.appending(path: ".claude/worktrees/live+probe")
		#expect(cwd.map { URL(filePath: $0).resolvingSymlinksInPath().standardizedFileURL.path } == worktree.resolvingSymlinksInPath().standardizedFileURL.path)
		#expect(try git(in: worktree, "branch", "--show-current") == "worktree-live+probe")
		await driver.stop()
		_ = await messages.readToEnd()
	}

	@discardableResult private func git(in directory: URL, _ arguments: String...) throws -> String {
		let process = Process()
		let output = Pipe()
		process.executableURL = URL(filePath: "/usr/bin/git")
		process.arguments = ["-C", directory.path(percentEncoded: false)] + arguments
		process.standardOutput = output
		try process.run()
		let data = output.fileHandleForReading.readDataToEndOfFile()
		process.waitUntilExit()
		return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
	}
}
