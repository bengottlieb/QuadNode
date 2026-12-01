import Darwin
import Foundation
import QuadModels

#if os(macOS)
	actor CodexRPCConnection {
		let child: Process
		private let input: FileHandle
		let output: FileHandle
		private var nextID = 0
		private var pending = [Int: CheckedContinuation<JSONValue, any Error>]()
		private(set) var closed = false

		init(executable: URL, arguments: [String], environment: [String: String]) throws {
			let process = Process(), stdin = Pipe(), stdout = Pipe()
			process.executableURL = executable
			process.arguments = arguments
			var env = environment
			env["PATH"] = executable.deletingLastPathComponent().path + ":" + (env["PATH"] ?? "/usr/bin:/bin")
			process.environment = env
			process.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
			process.standardInput = stdin
			process.standardOutput = stdout
			process.standardError = FileHandle.nullDevice
			input = stdin.fileHandleForWriting
			output = stdout.fileHandleForReading
			child = process
			_ = fcntl(input.fileDescriptor, F_SETNOSIGPIPE, 1)
			try process.run()
		}

		deinit {
			try? input.close()
			Self.stop(child)
		}

		private static func stop(_ child: Process) {
			guard child.isRunning else { return }
			child.terminate()
			Task {
				try? await Task.sleep(for: .seconds(1))
				if child.isRunning { kill(child.processIdentifier, SIGKILL) }
			}
		}

		func notifyInitialized() throws { try send(["method": .string("initialized")]) }

		func request(_ method: String, _ params: [String: JSONValue]) async throws -> JSONValue {
			try Task.checkCancellation()
			guard !closed else { throw CodexHistoryError.disconnected }
			nextID += 1
			let id = nextID
			let deadline = Task {
				try await Task.sleep(for: .seconds(30))
				guard pending[id] != nil else { return }
				fail(id, with: CodexHistoryError.timedOut)
				close()
			}
			defer { deadline.cancel() }
			return try await withTaskCancellationHandler {
				try await withCheckedThrowingContinuation { reply in
					pending[id] = reply
					do {
						try send(["id": .number(Double(id)), "method": .string(method), "params": .object(params)])
					} catch {
						close()
					}
				}
			} onCancel: {
				Task { await self.fail(id, with: CancellationError()) }
			}
		}

		private func send(_ fields: [String: JSONValue]) throws {
			let data = try JSONEncoder().encode(JSONValue.object(fields))
			try input.write(contentsOf: data + [0x0a])
		}

		func receive(_ line: Data) {
			guard let message = try? JSONDecoder().decode(JSONValue.self, from: line) else { close(); return }
			guard message["method"] == nil, let id = message["id"]?.doubleValue.flatMap(Int.init(exactly:)),
				  let reply = pending.removeValue(forKey: id) else { return }
			if let error = message["error"] {
				reply.resume(throwing: CodexHistoryError.server(error["code"]?.doubleValue.flatMap(Int.init(exactly:)), error["message"]?.stringValue ?? "Session history request failed."))
			} else if let result = message["result"] {
				reply.resume(returning: result)
			} else { reply.resume(throwing: CodexHistoryError.invalidReply) }
		}

		private func fail(_ id: Int, with error: any Error) {
			pending.removeValue(forKey: id)?.resume(throwing: error)
		}

		func close() {
			guard !closed else { return }
			closed = true
			try? input.close()
			Self.stop(child)
			for (_, reply) in pending { reply.resume(throwing: CodexHistoryError.disconnected) }
			pending.removeAll()
		}
	}
#endif
