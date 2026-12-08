import Foundation

#if os(macOS)
	public extension CLIConfiguration {
		/// The `--permission-mode` values the CLI accepts (`claude --help` 2.1.332 lists all but `default`, which it
		/// still accepts and records in transcripts).
		static let knownPermissionModes: Set<String> = ["default", "manual", "acceptEdits", "plan", "auto", "dontAsk", "bypassPermissions"]

		/// Which `--permission-mode` to pass: an explicit choice in Settings wins; else the mode a continued session last
		/// ran in, when the CLI accepts it; else nil (no flag: the CLI applies its own settings).
		static func permissionMode(setting: String?, recorded: String?) -> String? {
			if let setting { return setting }
			guard let recorded, knownPermissionModes.contains(recorded) else { return nil }
			return recorded
		}
	}
#endif
