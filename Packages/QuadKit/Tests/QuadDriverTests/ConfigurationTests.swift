import Foundation
import Testing
@testable import QuadDriver

struct ConfigurationTests {
	static let base = ["-p", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose", "--include-partial-messages", "--permission-prompt-tool", "stdio"]
	let cwd = URL(filePath: "/tmp/project")

	@Test func noPermissionModeByDefault() {
		#expect(CLIConfiguration(workingDirectory: cwd).arguments == Self.base)
	}

	@Test func permissionModeIsPassed() {
		#expect(CLIConfiguration(workingDirectory: cwd, permissionMode: "auto").arguments == Self.base + ["--permission-mode", "auto"])
	}

	@Test func resumeAndModel() {
		let configuration = CLIConfiguration(workingDirectory: cwd, model: "haiku", resumeSessionId: "abc")
		#expect(configuration.arguments == Self.base + ["--model", "haiku", "--resume", "abc"])
	}

	@Test func forkAddsForkSession() {
		let configuration = CLIConfiguration(workingDirectory: cwd, resumeSessionId: "abc", forkSession: true, permissionMode: nil, extraArguments: ["--no-session-persistence"])
		#expect(configuration.arguments == Self.base + ["--resume", "abc", "--fork-session", "--no-session-persistence"])
	}

	@Test func nameIsPassed() {
		let configuration = CLIConfiguration(workingDirectory: cwd, resumeSessionId: "abc", forkSession: true, name: "Fork of Demo")
		#expect(configuration.arguments == Self.base + ["--resume", "abc", "--fork-session", "--name", "Fork of Demo"])
	}

	@Test func worktreeIsPassed() {
		let configuration = CLIConfiguration(workingDirectory: cwd, model: "haiku", worktree: "brisk-otter")
		#expect(configuration.arguments == Self.base + ["--model", "haiku", "--worktree", "brisk-otter"])
		#expect(!CLIConfiguration(workingDirectory: cwd).arguments.contains("--worktree"))
	}

	@Test func forkWithoutResumeIsIgnored() {
		#expect(!CLIConfiguration(workingDirectory: cwd, forkSession: true).arguments.contains("--fork-session"))
	}

	@Test func forkedSessionIdComesFromInit() async {
		#expect(await CLIDriver(configuration: CLIConfiguration(workingDirectory: cwd, resumeSessionId: "abc", forkSession: true)).sessionId == nil)
	}
}

/// Explicit Settings choice, then the session's last recorded mode (if the CLI accepts it), then no flag.
struct PermissionModePrecedenceTests {
	@Test func explicitSettingWins() {
		#expect(CLIConfiguration.permissionMode(setting: "default", recorded: "auto") == "default")
		#expect(CLIConfiguration.permissionMode(setting: "plan", recorded: nil) == "plan")
	}

	@Test func recordedModeWhenSettingFollowsCLI() {
		#expect(CLIConfiguration.permissionMode(setting: nil, recorded: "auto") == "auto")
		#expect(CLIConfiguration.permissionMode(setting: nil, recorded: "bypassPermissions") == "bypassPermissions")
	}

	@Test func noFlagWithoutARecordedMode() {
		#expect(CLIConfiguration.permissionMode(setting: nil, recorded: nil) == nil)
	}

	@Test func unknownRecordedModeMeansNoFlag() {
		#expect(CLIConfiguration.permissionMode(setting: nil, recorded: "futureMode") == nil)
		#expect(CLIConfiguration.permissionMode(setting: nil, recorded: "") == nil)
	}
}

struct EnvironmentTests {
	@Test func stripsAuthAndParentSessionVariables() {
		let base = ["HOME": "/Users/me", "ANTHROPIC_API_KEY": "sk", "ANTHROPIC_BASE_URL": "http://x", "ANTHROPIC_AUTH_TOKEN": "t", "ANTHROPIC_MODEL": "keep", "CLAUDECODE": "1", "CLAUDE_CODE_ENTRYPOINT": "cli", "CLAUDE_CODE_SSE_PORT": "1", "CLAUDE_AGENT_SDK_VERSION": "1", "CLAUDE_CONFIG_DIR": "/c", "PATH": "/usr/bin"]
		let environment = CLIEnvironment.make(base: base, executableDirectory: "/Users/me/.local/bin")
		#expect(Set(environment.keys) == ["HOME", "ANTHROPIC_MODEL", "CLAUDE_CONFIG_DIR", "PATH"])
	}

	@Test func pathPrependsExecutableAndCommonDirsWithoutDuplicates() {
		let environment = CLIEnvironment.make(base: ["PATH": "/usr/local/bin:/usr/bin:/bin"], executableDirectory: "/Users/me/.local/bin")
		#expect(environment["PATH"] == "/Users/me/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin")
	}

	@Test func missingPathGetsFallback() {
		let environment = CLIEnvironment.make(base: [:], executableDirectory: nil)
		#expect(environment["PATH"] == "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin")
	}

	@Test func overridesWinAndCanRestoreAPIKey() {
		let environment = CLIEnvironment.make(base: ["ANTHROPIC_API_KEY": "inherited"], executableDirectory: nil, overrides: ["ANTHROPIC_API_KEY": "chosen", "PATH": "/custom"])
		#expect(environment["ANTHROPIC_API_KEY"] == "chosen")
		#expect(environment["PATH"] == "/custom")
	}

	@Test func signInCommandUnsetsKeysAndQuotesPath() {
		let command = CLIDriver.signInCommand(executableURL: URL(filePath: "/Users/me/it's/claude"))
		#expect(command == #"env -u ANTHROPIC_API_KEY -u ANTHROPIC_BASE_URL -u ANTHROPIC_AUTH_TOKEN '/Users/me/it'\''s/claude' auth login"#)
	}
}
