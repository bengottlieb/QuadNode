import Foundation

#if os(macOS)
	/// Builds the child process environment. A GUI app has neither the login-shell PATH nor a reason to pass on
	/// a parent agent's identity, so we strip auth/session variables and make sure common install dirs are on PATH.
	public enum CLIEnvironment {
		/// Removed so the CLI uses the user's own `claude auth login`.
		public static let removedKeys: Set<String> = ["ANTHROPIC_API_KEY", "ANTHROPIC_BASE_URL", "ANTHROPIC_AUTH_TOKEN", "CLAUDECODE"]
		/// Removed so a child doesn't inherit a parent claude session's identity.
		public static let removedPrefixes = ["CLAUDE_CODE_", "CLAUDE_AGENT_SDK_"]
		static let extraPathDirectories = ["/opt/homebrew/bin", "/usr/local/bin"]
		static let fallbackPath = "/usr/bin:/bin:/usr/sbin:/sbin"

		public static func make(base: [String: String], executableDirectory: String?, overrides: [String: String] = [:]) -> [String: String] {
			var environment = base.filter { key, _ in !removedKeys.contains(key) && !removedPrefixes.contains { key.hasPrefix($0) } }
			let existing = (environment["PATH"].flatMap { $0.isEmpty ? nil : $0 } ?? fallbackPath).split(separator: ":").map(String.init)
			var seen = Set<String>()
			let path = ([executableDirectory].compactMap { $0 } + extraPathDirectories + existing).filter { seen.insert($0).inserted }
			environment["PATH"] = path.joined(separator: ":")
			environment.merge(overrides) { _, override in override }
			return environment
		}

		/// The environment for launching `executable` from this process, with the login shell's PATH when it
		/// could be resolved (else this process's PATH).
		static func forLaunching(_ executable: URL, overrides: [String: String] = [:]) async -> [String: String] {
			make(base: ProcessInfo.processInfo.environment, loginPath: await LoginShellPath.cached.value, executableDirectory: executable.deletingLastPathComponent().path, overrides: overrides)
		}

		/// `make` with `loginPath` (when non-nil) replacing the base PATH.
		static func make(base: [String: String], loginPath: String?, executableDirectory: String?, overrides: [String: String] = [:]) -> [String: String] {
			var base = base
			if let loginPath { base["PATH"] = loginPath }
			return make(base: base, executableDirectory: executableDirectory, overrides: overrides)
		}
	}
#endif
