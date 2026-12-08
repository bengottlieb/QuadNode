import Foundation

#if os(macOS)
	/// Runs one read-only git command synchronously on the calling thread (a `BlockingIO` thread).
	enum GitCommand {
		static let timeout: Duration = .seconds(30)

		/// Stdout, or nil if git can't start, exits non-zero or runs past `timeout`. Never takes optional locks (so it
		/// doesn't contend with the user's own git), never prompts, and ignores `GIT_*` variables the app inherited.
		static func run(_ git: URL, in directory: String, _ arguments: [String]) -> String? {
			let process = Process()
			let output = Pipe()
			process.executableURL = git
			process.arguments = ["--no-optional-locks", "-C", directory] + arguments
			var environment = ProcessInfo.processInfo.environment.filter { !$0.key.hasPrefix("GIT_") }
			environment["GIT_TERMINAL_PROMPT"] = "0"
			environment["LC_ALL"] = "C"
			process.environment = environment
			process.standardInput = FileHandle.nullDevice
			process.standardOutput = output
			process.standardError = FileHandle.nullDevice
			do { try process.run() } catch { return nil }
			let watchdog = Task.detached {
				try await Task.sleep(for: timeout)
				if process.isRunning { process.terminate() }
			}
			let data = output.fileHandleForReading.readDataToEndOfFile()
			process.waitUntilExit()
			watchdog.cancel()
			guard process.terminationReason == .exit, process.terminationStatus == 0 else { return nil }
			return String(decoding: data, as: UTF8.self)
		}
	}
#endif
