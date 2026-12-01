import Foundation

#if os(macOS)
	/// Compare the entry actually displaced by the swap, closing the gap between preflight and rename.
	enum SettingsExchange {
		static func replace(_ original: SettingsSnapshot, at target: URL, with staged: URL, data: Data) throws {
			var proposed = stat()
			guard lstat(staged.path, &proposed) == 0 else { throw GuardSettingsFile.posixError() }
			guard swap(staged, target) else {
				let error = GuardSettingsFile.posixError()
				unlink(staged.path)
				throw error
			}
			guard let displaced = try? SettingsSnapshot.read(staged), matches(original.info, data: original.data, file: displaced) else {
				throw restore(target: target, displaced: staged, proposed: proposed, data: data)
			}
			// Keep the actual displaced inode as the backup. Writes through previously open handles survive.
			let backupMode = displaced.info.st_mode & 0o600
			let backupPath = target.path + ".bak-quadnode"
			if displaced.info.st_nlink > 1 {
				// Tightening permissions on a hard link would also change the user’s other file.
				guard let copy = try? GuardSettingsFile.stage(displaced.data, beside: target, mode: backupMode) else {
					throw GuardInstallerError.savedConflictingSettings(staged)
				}
				defer { unlink(copy.path) }
				guard rename(copy.path, backupPath) == 0 else { throw GuardInstallerError.savedConflictingSettings(staged) }
				unlink(staged.path)
				return
			}
			guard chmod(staged.path, backupMode) == 0, rename(staged.path, backupPath) == 0 else {
				throw GuardInstallerError.savedConflictingSettings(staged)
			}
		}

		/// If someone replaced the proposal before recovery, keep both versions. Another write during
		/// the recovery swap itself is captured at the displaced path and retained there too.
		static func restore(target: URL, displaced: URL, proposed: stat, data: Data) -> GuardInstallerError {
			guard matches(proposed, data: data, at: target), swap(displaced, target) else {
				return .savedConflictingSettings(displaced)
			}
			guard matches(proposed, data: data, at: displaced) else { return .savedConflictingSettings(displaced) }
			unlink(displaced.path)
			return .settingsChanged
		}

		private static func swap(_ first: URL, _ second: URL) -> Bool {
			renamex_np(first.path, second.path, UInt32(RENAME_SWAP)) == 0
		}

		private static func matches(_ info: stat, data: Data, at url: URL) -> Bool {
			guard let file = try? SettingsSnapshot.read(url) else { return false }
			return matches(info, data: data, file: file)
		}

		private static func matches(_ info: stat, data: Data, file: SettingsSnapshot) -> Bool {
			file.info.st_dev == info.st_dev && file.info.st_ino == info.st_ino && file.info.st_mode == info.st_mode && file.data == data
		}
	}
#endif
