import Foundation

#if os(macOS)
	/// Finds the `claude` executable without relying on the GUI app's PATH.
	enum CLILocator {
		static var candidatePaths: [String] {
			[NSHomeDirectory() + "/.local/bin/claude", "/opt/homebrew/bin/claude", "/usr/local/bin/claude"]
		}

		static func locate(configured: URL?) async -> URL? {
			let files = FileManager.default
			if let configured { return files.isExecutableFile(atPath: configured.path) ? configured : nil }
			if let path = candidatePaths.first(where: { files.isExecutableFile(atPath: $0) }) { return URL(filePath: path) }
			return await loginShellLookup()
		}

		/// `/bin/zsh -lc 'command -v claude'`, for installs outside the usual places.
		static func loginShellLookup() async -> URL? {
			guard let output = try? await ProcessOutput.run(URL(filePath: "/bin/zsh"), arguments: ["-lc", "command -v claude"]) else { return nil }
			let path = output.text.trimmingCharacters(in: .whitespacesAndNewlines)
			guard path.hasPrefix("/"), FileManager.default.isExecutableFile(atPath: path) else { return nil }
			return URL(filePath: path)
		}
	}
#endif
