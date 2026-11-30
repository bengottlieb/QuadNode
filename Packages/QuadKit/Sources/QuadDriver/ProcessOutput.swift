import Foundation

#if os(macOS)
	/// Runs a short-lived process to completion and captures its stdout.
	struct ProcessOutput: Sendable {
		let status: Int32
		let stdout: Data

		var text: String { String(decoding: stdout, as: UTF8.self) }

		static func run(_ executable: URL, arguments: [String], environment: [String: String]? = nil) async throws -> ProcessOutput {
			let process = Process()
			let output = Pipe()
			process.executableURL = executable
			process.arguments = arguments
			if let environment { process.environment = environment }
			process.standardInput = FileHandle.nullDevice
			process.standardOutput = output
			process.standardError = FileHandle.nullDevice
			let (exits, exit) = AsyncStream.makeStream(of: Int32.self)
			process.terminationHandler = { exit.yield($0.terminationStatus); exit.finish() }
			try process.run()
			var data = Data()
			await output.fileHandleForReading.forEachLine { data.append($0); data.append(UInt8(ascii: "\n")) }
			var status: Int32 = -1
			for await code in exits { status = code }
			return ProcessOutput(status: status, stdout: data)
		}
	}

	extension FileHandle {
		/// Calls `body` with each line (without the `\n`) until EOF. Splits only on LF: `bytes.lines` also splits on
		/// U+2028/U+2029, which JSON from the CLI may contain unescaped.
		func forEachLine(_ body: (Data) async -> Void) async {
			var buffer = Data()
			for await chunk in chunks {
				buffer.append(chunk)
				while let newline = buffer.firstIndex(of: UInt8(ascii: "\n")) {
					await body(Data(buffer[buffer.startIndex..<newline]))
					buffer.removeSubrange(buffer.startIndex...newline)
				}
			}
			if !buffer.isEmpty { await body(buffer) }
		}

		/// Data as it arrives, finishing at EOF. Uses `readabilityHandler` because `FileHandle.bytes` on a pipe
		/// holds data back until its buffer fills or the writer closes, which stalls an interactive CLI.
		private var chunks: AsyncStream<Data> {
			let (stream, continuation) = AsyncStream.makeStream(of: Data.self)
			readabilityHandler = { handle in
				let data = handle.availableData
				if data.isEmpty {
					handle.readabilityHandler = nil
					continuation.finish()
				} else {
					continuation.yield(data)
				}
			}
			return stream
		}
	}
#endif
