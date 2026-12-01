import Foundation

#if os(macOS)
	public enum CLIDriverError: Error, Sendable, Equatable {
		case executableNotFound
		case alreadyStarted
		case notRunning
		case shutdownTimedOut
		/// The CLI answered one of our control requests with an error.
		case controlRequestFailed(String)
		/// The process exited before answering a control request.
		case processExited
	}

	extension CLIDriverError: LocalizedError {
		public var errorDescription: String? {
			switch self {
			case .executableNotFound: "The claude executable wasn't found."
			case .alreadyStarted: "The agent is already running."
			case .notRunning: "The agent isn't running."
			case .shutdownTimedOut: "The agent is still running. Try stopping it again."
			case .controlRequestFailed(let message): "The agent refused the request: \(message)"
			case .processExited: "The agent exited."
			}
		}
	}

	/// How the CLI process ended. Available as `CLIDriver.termination` once `messages` has finished.
	public struct CLITermination: Sendable, Hashable {
		public enum Reason: Sendable, Hashable {
			case exited
			/// Killed by a signal (e.g. `stop()` had to terminate it); `status` is the signal number.
			case signal
		}

		public let reason: Reason
		public let status: Int32
		/// The tail of stderr (bounded), for error display.
		public let stderr: String

		public var isSuccess: Bool { reason == .exited && status == 0 }

		public init(reason: Reason, status: Int32, stderr: String) {
			self.reason = reason
			self.status = status
			self.stderr = stderr
		}
	}
#endif
