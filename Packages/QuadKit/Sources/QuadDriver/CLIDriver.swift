import Foundation
import QuadModels

#if os(macOS)
	/// Owns one claude CLI process: writes `StdinMessage`s to stdin and publishes every stdout line
	/// as a `StreamMessage`. The process stays alive across turns until `stop()`.
	/// Permission prompts arrive as `.controlRequest` with `.canUseTool`; answer them with `respond(to:with:)`.
	/// A `.controlCancelRequest` with the same id withdraws one (dismiss its UI, don't answer).
	public actor CLIDriver {
		public let configuration: CLIConfiguration
		/// Every decoded stdout line, in order (control responses and auto-answered requests included).
		/// Finishes after the process exits; `termination` is set by then.
		public nonisolated let messages: AsyncStream<StreamMessage>
		let continuation: AsyncStream<StreamMessage>.Continuation
		/// The session id: from `system/init` (sent at the start of each turn), preset to `resumeSessionId` when resuming without forking.
		public internal(set) var sessionId: String?
		/// The `initialize` reply (commands, models, account, ...); nil until the CLI answers it. `start()` sends it.
		public internal(set) var initializeInfo: JSONValue?
		/// Set when the process has exited, before `messages` finishes.
		public internal(set) var termination: CLITermination?
		/// The resolved `claude` executable, once started.
		public private(set) var executableURL: URL?

		var process: Process?
		private var isStarting = false
		private var stopRequested = false
		var stdin: FileHandle?
		var stderrBuffer = Data()
		static let stderrLimit = 64 * 1024
		var pendingControlRequests: [String: CheckedContinuation<JSONValue, any Error>] = [:]
		var openPermissionRequests: Set<String> = []

		public init(configuration: CLIConfiguration) {
			self.configuration = configuration
			(messages, continuation) = AsyncStream.makeStream(of: StreamMessage.self)
			if !configuration.forkSession { sessionId = configuration.resumeSessionId }
		}

		public var isRunning: Bool { process?.isRunning ?? false }

		/// The tail of the CLI's stderr so far (at most 64 KB).
		public var stderrText: String { String(decoding: stderrBuffer, as: UTF8.self) }

		/// Launches the process in `configuration.workingDirectory` and sends `initialize` (answer lands in `initializeInfo`).
		public func start() async throws {
			guard !stopRequested else { throw CancellationError() }
			guard !isStarting, process == nil else { throw CLIDriverError.alreadyStarted }
			isStarting = true
			defer { isStarting = false }
			guard let executable = await CLILocator.locate(configured: configuration.executableURL) else { throw CLIDriverError.executableNotFound }
			var environment = await CLIEnvironment.forLaunching(executable, overrides: configuration.environmentOverrides)
			guard !stopRequested else { throw CancellationError() }
			try Task.checkCancellation()
			let process = Process()
			let (input, output, errors) = (Pipe(), Pipe(), Pipe())
			process.executableURL = executable
			process.arguments = configuration.arguments
			process.currentDirectoryURL = configuration.workingDirectory
			environment["PWD"] = configuration.workingDirectory.path
			process.environment = environment
			(process.standardInput, process.standardOutput, process.standardError) = (input, output, errors)
			_ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
			let (exits, exit) = AsyncStream.makeStream(of: CLITermination.self)
			process.terminationHandler = { process in
				let reason: CLITermination.Reason = process.terminationReason == .exit ? .exited : .signal
				exit.yield(CLITermination(reason: reason, status: process.terminationStatus, stderr: ""))
				exit.finish()
			}
			try process.run()
			self.process = process
			self.executableURL = executable
			stdin = input.fileHandleForWriting
			Task { await self.pump(stdout: output.fileHandleForReading, stderr: errors.fileHandleForReading, exits: exits) }
			Task { _ = try? await self.initialize() }
		}

		/// Gives the process time to exit after EOF and after SIGTERM. False means it still owns the session.
		@discardableResult public func stop(gracePeriod: Duration = .seconds(3), terminationTimeout: Duration = .seconds(3)) async -> Bool {
			stopRequested = true
			guard let process else {
				continuation.finish()
				return true
			}
			try? stdin?.close()
			stdin = nil
			if await Self.waitForExit(process, timeout: gracePeriod) { return true }
			if process.isRunning { process.terminate() }
			return await Self.waitForExit(process, timeout: terminationTimeout)
		}

		private static func waitForExit(_ process: Process, timeout: Duration) async -> Bool {
			// Closing a window can cancel its task. Still observe the full timeout without busy-waiting.
			await Task {
				let deadline = ContinuousClock.now + timeout
				while process.isRunning, ContinuousClock.now < deadline {
					try? await Task.sleep(for: .milliseconds(25))
				}
				return !process.isRunning
			}.value
		}
	}
#endif
