import Foundation
import QuadModels

#if os(macOS)
	public enum GuardInstallerError: Error, Sendable, Equatable, LocalizedError {
		/// The settings file isn't a JSON object, so it was left alone.
		case settingsNotEditable
		case helperMissing

		public var errorDescription: String? {
			switch self {
			case .settingsNotEditable: "The agent settings file isn't valid JSON, so it wasn't changed."
			case .helperMissing: "The conversation guard helper is missing from the app."
			}
		}
	}

	/// Installs the conversation guard: copies the `quadnode-guard` helper to Application Support and
	/// registers it as SessionStart, Stop, UserPromptSubmit and SessionEnd hooks in the CLI's user settings.
	/// Our hook entries are recognized by the helper path; nothing else in the settings file changes.
	public struct GuardInstaller: Sendable {
		public let settingsURL: URL
		public let helperURL: URL

		public init(settingsURL: URL = GuardInstaller.defaultSettingsURL, helperURL: URL = GuardInstaller.defaultHelperURL) {
			self.settingsURL = settingsURL
			self.helperURL = helperURL
		}

		/// `~/.claude/settings.json`: hooks there apply to every CLI process of this user.
		public static var defaultSettingsURL: URL {
			FileManager.default.homeDirectoryForCurrentUser.appending(path: ".claude/settings.json")
		}

		/// `~/Library/Application Support/QuadNode/bin/quadnode-guard`: stable even if the app moves.
		public static var defaultHelperURL: URL {
			URL.applicationSupportDirectory.appending(path: "QuadNode/bin/\(ConversationGuard.helperName)")
		}

		/// The helper embedded in the running app (`Contents/Helpers`).
		public static var bundledHelperURL: URL {
			Bundle.main.bundleURL.appending(path: "Contents/Helpers/\(ConversationGuard.helperName)")
		}

		/// The hook command for one event; the path is quoted for the shell the CLI runs it in.
		public func command(for event: ConversationGuard.Event) -> String {
			let path = helperURL.path(percentEncoded: false).replacing("\\", with: "\\\\").replacing("\"", with: "\\\"").replacing("$", with: "\\$").replacing("`", with: "\\`")
			return "\"\(path)\" \(event.rawValue)"
		}

		/// All of our hooks are registered with the current helper path.
		public var isInstalled: Bool {
			guard let data = try? Data(contentsOf: settingsURL) else { return false }
			let commands = HookSettingsCommands(data: data)
			return ConversationGuard.Event.allCases.allSatisfy { commands.contains(command(for: $0), in: $0.hookEventName) }
		}

		/// Copies the helper into place, then adds whichever of our hooks are missing. Idempotent.
		public func install(helperSource: URL = GuardInstaller.bundledHelperURL) throws {
			guard FileManager.default.isExecutableFile(atPath: helperSource.path(percentEncoded: false)) else { throw GuardInstallerError.helperMissing }
			try copyHelper(from: helperSource)
			let original = (try? Data(contentsOf: settingsURL)) ?? Data()
			var editor = try editor(for: original)
			let commands = HookSettingsCommands(data: original)
			for event in ConversationGuard.Event.allCases where !commands.contains(command(for: event), in: event.hookEventName) {
				try editor.append(entry(for: event), to: event.hookEventName)
			}
			try save(editor.data, replacing: original)
		}

		/// Removes our hook entries (only entries whose every hook runs our helper).
		public func uninstall() throws {
			guard let original = try? Data(contentsOf: settingsURL) else { return }
			var editor = try editor(for: original)
			let helperPath = helperURL.path(percentEncoded: false)
			guard try editor.removeElements(where: { HookSettingsCommands.isOnly(helperPath, in: $0) }) else { return }
			try save(editor.data, replacing: original)
		}

		private func editor(for data: Data) throws -> HookSettingsEditor {
			do { return try HookSettingsEditor(data: data) } catch { throw GuardInstallerError.settingsNotEditable }
		}

		/// One hook group, on one line: `{"hooks": [{"type": "command", "command": "…", "timeout": 10}]}`.
		func entry(for event: ConversationGuard.Event) -> String {
			"{\"hooks\": [{\"type\": \"command\", \"command\": \(HookSettingsEditor.quoted(command(for: event))), \"timeout\": 10}]}"
		}
	}
#endif
