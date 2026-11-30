import Foundation
import SharedSettings

/// Path to the `claude` executable; empty means locate it on the login shell's PATH.
public struct ExecutablePathSetting: SettingsKey {
	public static let defaultValue = ""
}

/// `--model` for new sessions; empty means the CLI's default.
public struct DefaultModelSetting: SettingsKey {
	public static let defaultValue = ""
}

/// `--permission-mode` for new sessions. `default` sends every ask to the approval UI;
/// empty means the user's CLI setting.
public struct PermissionModeSetting: SettingsKey {
	public static let defaultValue = "default"
}

/// The current settings, resolved to CLI flag values (nil = let the CLI decide).
struct AgentSettings {
	let executableURL: URL?
	let model: String?
	let permissionMode: String?

	static var current: AgentSettings {
		let path = ExecutablePathSetting.sharedValue.trimmingCharacters(in: .whitespaces)
		let model = DefaultModelSetting.sharedValue.trimmingCharacters(in: .whitespaces)
		let mode = PermissionModeSetting.sharedValue
		return AgentSettings(executableURL: path.isEmpty ? nil : URL(filePath: path), model: model.isEmpty ? nil : model, permissionMode: mode.isEmpty ? nil : mode)
	}

	/// Permission modes the CLI accepts, with display names; "" defers to the CLI's own setting.
	static let permissionModes: [(value: String, name: String)] = [
		("", "CLI setting"), ("default", "Ask for approval"), ("acceptEdits", "Accept edits"),
		("plan", "Plan only"), ("auto", "Automatic"), ("bypassPermissions", "Bypass permissions"),
	]
}
