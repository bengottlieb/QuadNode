import Foundation

#if os(macOS)
	enum CodexExecutable {
		static func locate() -> URL? {
			let manager = FileManager.default
			let home = manager.homeDirectoryForCurrentUser.path
			let apps = ["/Applications", home + "/Applications"]
			var paths = apps.flatMap { directory in
				[directory + "/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex",
				 directory + "/Codex.app/Contents/Resources/codex"]
			}
			let env = ProcessInfo.processInfo.environment
			paths += (env["PATH"] ?? "").split(separator: ":").filter { $0.hasPrefix("/") }.map { $0 + "/codex" }
			let versions = (env["NVM_DIR"] ?? home + "/.nvm") + "/versions/node"
			let nodes = (try? manager.contentsOfDirectory(atPath: versions)) ?? []
			paths += nodes.sorted { $0.localizedStandardCompare($1) == .orderedDescending }.map { versions + "/" + $0 + "/bin/codex" }
			paths += [home + "/.local/bin/codex", "/opt/homebrew/bin/codex", "/usr/local/bin/codex"]
			return paths.first(where: manager.isExecutableFile(atPath:)).map { URL(filePath: $0) }
		}
	}
#endif
