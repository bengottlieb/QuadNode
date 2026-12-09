import Foundation

#if os(macOS)
	/// Runs `codex exec review` in a folder, off the main actor: read-only sandbox, ephemeral, stdin closed, its output
	/// and log in a temp folder that's removed afterwards. Cancelling the calling task terminates Codex.
	public enum CodexReviewRunner {
		/// The final review (the `-o` file). Throws `CodexReviewError`, or `CancellationError` once cancelled.
		@concurrent public static func run(_ request: CodexReviewRequest, in folder: String, codex: URL? = nil) async throws -> String {
			guard let codex = codex ?? CodexExecutable.locate() else { throw CodexReviewError.notInstalled }
			let scratch = FileManager.default.temporaryDirectory.appending(path: "CodexReview-\(UUID().uuidString)")
			try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
			defer { try? FileManager.default.removeItem(at: scratch) }
			let output = scratch.appending(path: "review.md"), logURL = scratch.appending(path: "log.txt")
			FileManager.default.createFile(atPath: logURL.path, contents: nil)
			let log = try FileHandle(forWritingTo: logURL)
			defer { try? log.close() }

			let process = Process()
			process.executableURL = codex
			process.arguments = request.arguments(outputPath: output.path)
			process.currentDirectoryURL = URL(filePath: folder)
			process.environment = environment(for: codex)
			process.standardInput = FileHandle.nullDevice
			process.standardOutput = log
			process.standardError = log
			let status = try await run(process)
			let logText = (try? String(contentsOf: logURL, encoding: .utf8)) ?? ""
			guard status == 0 else { throw CodexReviewError(exitStatus: status, log: logText) }
			let review = (try? String(contentsOf: output, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
			guard !review.isEmpty else { throw CodexReviewError.noReview(log: CodexReviewError.tail(of: logText)) }
			return review
		}

		/// The app's environment without the agent CLI's own variables (`CLAUDE_CODE_*`, `ANTHROPIC_*`, `CLAUDECODE`), with
		/// Codex's folder first on `PATH` (an npm install's `codex` finds its `node` there).
		static func environment(for codex: URL, base: [String: String] = ProcessInfo.processInfo.environment) -> [String: String] {
			var environment = base.filter { key, _ in !key.hasPrefix("CLAUDE_CODE_") && !key.hasPrefix("ANTHROPIC_") && key != "CLAUDECODE" }
			environment["PATH"] = codex.deletingLastPathComponent().path + ":" + (environment["PATH"] ?? "/usr/bin:/bin")
			return environment
		}

		/// Waits for the exit status; on cancellation sends SIGTERM (Codex's npm launcher passes it on), SIGKILL if it's
		/// still running 3 s later, and throws `CancellationError`.
		private static func run(_ process: Process) async throws -> Int32 {
			let exit = AsyncStream<Int32>.makeStream()
			process.terminationHandler = { exit.continuation.yield($0.terminationStatus); exit.continuation.finish() }
			do { try process.run() } catch { throw CodexReviewError.notInstalled }
			let status = await withTaskCancellationHandler {
				await exit.stream.first { _ in true }
			} onCancel: {
				process.terminate()
				Task.detached {
					try? await Task.sleep(for: .seconds(3))
					if process.isRunning { kill(process.processIdentifier, SIGKILL) }
				}
			}
			try Task.checkCancellation()
			return status ?? -1
		}
	}
#endif
