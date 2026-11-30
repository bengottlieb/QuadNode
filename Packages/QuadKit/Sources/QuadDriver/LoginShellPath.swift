import Foundation

#if os(macOS)
	/// The user's login-shell PATH, resolved the way editors do (`$SHELL -lic`), so the CLI's Bash tool
	/// sees the same tools as Terminal. A GUI app launched from Finder only has the minimal launchd PATH.
	enum LoginShellPath {
		/// Resolved once per app run; nil when the shell couldn't be asked (callers fall back to the app's PATH).
		static let cached = Task<String?, Never> { await resolve() }

		private static let marker = "__QUADNODE_PATH__"

		/// Runs `shell -l -i -c` printing `$PATH` between markers (so rc-file chatter is ignored). Returns nil
		/// if there's no shell, it fails, or it doesn't answer within `timeout`.
		static func resolve(shell: String? = ProcessInfo.processInfo.environment["SHELL"], timeout: Duration = .seconds(5)) async -> String? {
			guard let shell, FileManager.default.isExecutableFile(atPath: shell) else { return nil }
			let process = Process()
			let output = Pipe()
			process.executableURL = URL(filePath: shell)
			process.arguments = ["-l", "-i", "-c", "printf '%s%s%s' '\(marker)' \"$PATH\" '\(marker)'"]
			process.standardInput = FileHandle.nullDevice
			process.standardOutput = output
			process.standardError = FileHandle.nullDevice
			let (chunks, continuation) = AsyncStream.makeStream(of: Data.self)
			output.fileHandleForReading.readabilityHandler = { handle in
				let data = handle.availableData
				if data.isEmpty { continuation.finish() } else { continuation.yield(data) }
			}
			do { try process.run() } catch { return nil }
			let timer = Task {
				try? await Task.sleep(for: timeout)
				continuation.finish()
			}
			var buffer = Data()
			var path: String?
			for await chunk in chunks {
				buffer.append(chunk)
				path = extract(from: buffer)
				if path != nil { break }
			}
			timer.cancel()
			output.fileHandleForReading.readabilityHandler = nil
			if process.isRunning { process.terminate() }
			return path
		}

		/// The text between the two markers, if both have arrived and it's non-empty.
		static func extract(from data: Data) -> String? {
			let parts = String(decoding: data, as: UTF8.self).components(separatedBy: marker)
			guard parts.count >= 3 else { return nil }
			let path = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
			return path.isEmpty ? nil : path
		}
	}
#endif
