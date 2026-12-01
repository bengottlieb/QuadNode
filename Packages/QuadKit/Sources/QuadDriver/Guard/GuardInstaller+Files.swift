import Foundation

#if os(macOS)
	extension GuardInstaller {
		/// Replaces the installed helper atomically (a CLI may be running the old one right now).
		func copyHelper(from source: URL) throws {
			let manager = FileManager.default
			try manager.createDirectory(at: helperURL.deletingLastPathComponent(), withIntermediateDirectories: true)
			let staging = helperURL.deletingLastPathComponent().appending(path: ".\(helperURL.lastPathComponent).\(UUID().uuidString)")
			try manager.copyItem(at: source, to: staging)
			try manager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: staging.path(percentEncoded: false))
			guard rename(staging.path(percentEncoded: false), helperURL.path(percentEncoded: false)) == 0 else {
				try? manager.removeItem(at: staging)
				throw CocoaError(.fileWriteUnknown)
			}
		}
	}

	/// Reads the hook commands registered in a settings file.
	struct HookSettingsCommands {
		private let hooks: [String: Any]

		init(data: Data) {
			let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
			hooks = root?["hooks"] as? [String: Any] ?? [:]
		}

		func contains(_ command: String, in event: String) -> Bool {
			let groups = hooks[event] as? [[String: Any]] ?? []
			return groups.contains { Self.commands(in: $0).contains(command) }
		}

		/// A hook group (one `hooks[event]` element) whose hooks all run the helper at `path`.
		static func isOnly(_ path: String, in element: Data) -> Bool {
			guard let group = (try? JSONSerialization.jsonObject(with: element)) as? [String: Any] else { return false }
			let commands = commands(in: group)
			return !commands.isEmpty && commands.allSatisfy { $0.contains(path) }
		}

		private static func commands(in group: [String: Any]) -> [String] {
			(group["hooks"] as? [[String: Any]] ?? []).map { $0["command"] as? String ?? "" }
		}
	}
#endif
