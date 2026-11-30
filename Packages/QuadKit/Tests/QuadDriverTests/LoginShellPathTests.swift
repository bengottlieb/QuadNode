import Foundation
import Testing
@testable import QuadDriver

struct LoginShellPathTests {
	@Test func missingShellFallsBack() async {
		#expect(await LoginShellPath.resolve(shell: nil) == nil)
		#expect(await LoginShellPath.resolve(shell: "/no/such/shell") == nil)
	}

	@Test func failingShellFallsBack() async {
		#expect(await LoginShellPath.resolve(shell: "/usr/bin/false") == nil)
	}

	@Test func slowShellTimesOut() async throws {
		let script = FileManager.default.temporaryDirectory.appending(path: "quadnode-slow-shell-\(UUID().uuidString).sh")
		try "#!/bin/sh\nsleep 10\n".write(to: script, atomically: true, encoding: .utf8)
		try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
		defer { try? FileManager.default.removeItem(at: script) }
		let start = ContinuousClock.now
		#expect(await LoginShellPath.resolve(shell: script.path, timeout: .milliseconds(300)) == nil)
		#expect(ContinuousClock.now - start < .seconds(5))
	}

	@Test func fallbackKeepsProcessPath() {
		let environment = CLIEnvironment.make(base: ["PATH": "/usr/bin:/bin"], loginPath: nil, executableDirectory: nil)
		#expect(environment["PATH"] == "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin")
	}

	@Test func loginPathReplacesProcessPath() {
		let environment = CLIEnvironment.make(base: ["PATH": "/usr/bin:/bin"], loginPath: "/Users/me/bin:/usr/bin", executableDirectory: nil)
		#expect(environment["PATH"] == "/opt/homebrew/bin:/usr/local/bin:/Users/me/bin:/usr/bin")
	}

	@Test func extractsBetweenMarkersIgnoringNoise() {
		let output = Data("motd noise\n__QUADNODE_PATH__/a:/b__QUADNODE_PATH__".utf8)
		#expect(LoginShellPath.extract(from: output) == "/a:/b")
		#expect(LoginShellPath.extract(from: Data("__QUADNODE_PATH__/a:/b".utf8)) == nil)
	}

	@Test func posixShellAnswers() async {
		let path = await LoginShellPath.resolve(shell: "/bin/sh")
		#expect(path?.contains("/usr/bin") == true)
	}
}
