import Foundation
import QuadModels
#if os(macOS)
import QuadDriver
#endif

/// What a `HostedSession` talks to: the CLI driver, or the fixture replay in debug demo mode.
public protocol SessionBackend: Sendable {
	var messages: AsyncStream<StreamMessage> { get }
	func start() async throws
	func send(_ message: StdinMessage) async throws
	/// Asks the agent to stop the current turn.
	func interrupt() async throws
	/// Prevents a pending launch and waits for the process to exit. Throws if it still owns the session.
	func shutdown() async throws
	/// After `messages` finished: why the process failed, or nil if it ended normally.
	func exitProblem() async -> String?
}

#if os(macOS)
	extension CLIDriver: SessionBackend {
		public func shutdown() async throws {
			guard await stop() else { throw CLIDriverError.shutdownTimedOut }
		}

		/// The exit status and the last lines of stderr, when the process didn't exit cleanly.
		public func exitProblem() async -> String? {
			guard let termination, !termination.isSuccess else { return nil }
			let how = termination.reason == .signal ? "was stopped by signal \(termination.status)" : "exited with status \(termination.status)"
			let tail = stderrText.split(separator: "\n").suffix(8).joined(separator: "\n")
			return "The agent \(how)." + (tail.isEmpty ? "" : "\n" + tail)
		}
	}

	public extension CLIConfiguration {
		/// A configuration using the executable, model and permission mode from Settings. `recordedPermissionMode` (the mode a
		/// continued session last ran in) applies when Settings leaves the mode to the CLI. `worktree`: start in a new git worktree.
		static func fromSettings(workingDirectory: URL, resumeSessionId: String? = nil, forkSession: Bool = false, name: String? = nil, worktree: String? = nil, recordedPermissionMode: String? = nil) -> CLIConfiguration {
			let settings = AgentSettings.current
			let mode = permissionMode(setting: settings.permissionMode, recorded: recordedPermissionMode)
			return CLIConfiguration(workingDirectory: workingDirectory, executableURL: settings.executableURL, model: settings.model, resumeSessionId: resumeSessionId, forkSession: forkSession, permissionMode: mode, name: name, worktree: worktree)
		}
	}
#endif
