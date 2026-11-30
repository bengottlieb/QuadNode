import Foundation

#if os(macOS)
	import AppKit

	extension CLIDriver {
		/// Shell command that signs the CLI in, without inherited API-key variables taking over.
		public static func signInCommand(executableURL: URL) -> String {
			let unset = ["ANTHROPIC_API_KEY", "ANTHROPIC_BASE_URL", "ANTHROPIC_AUTH_TOKEN"].map { "-u \($0)" }.joined(separator: " ")
			let path = executableURL.path.replacingOccurrences(of: "'", with: "'\\''")
			return "env \(unset) '\(path)' auth login"
		}

		/// Opens Terminal running `claude auth login` (via a temporary `.command` file). Re-check `authStatus()` afterwards.
		@MainActor public static func openSignInInTerminal(executableURL: URL? = nil) async throws {
			guard let executable = await CLILocator.locate(configured: executableURL) else { throw CLIDriverError.executableNotFound }
			let script = FileManager.default.temporaryDirectory.appending(path: "claude-sign-in.command")
			try "#!/bin/zsh -l\n\(signInCommand(executableURL: executable))\n".write(to: script, atomically: true, encoding: .utf8)
			try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
			guard NSWorkspace.shared.open(script) else { throw CocoaError(.fileNoSuchFile) }
		}
	}
#endif
