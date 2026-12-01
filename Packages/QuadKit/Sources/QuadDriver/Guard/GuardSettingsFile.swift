import Foundation

#if os(macOS)
	/// Serializes QuadNode edits on the containing directory: its lock survives atomic settings replacements.
	enum GuardSettingsFile {
		static func edit(at url: URL, createDirectory: Bool, _ edit: (Data?) throws -> Data?) throws {
			let target = url.resolvingSymlinksInPath()
			let directory = target.deletingLastPathComponent()
			if createDirectory { try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true) }
			let fd = open(directory.path, O_RDONLY | O_DIRECTORY | O_CLOEXEC)
			if fd < 0, errno == ENOENT, !createDirectory { return }
			guard fd >= 0 else { throw posixError() }
			defer { close(fd) }
			guard flock(fd, LOCK_EX) == 0 else { throw posixError() }
			let original = try SettingsSnapshot.read(target)
			guard let data = try edit(original?.data), original?.data != data else { return }
			let mode = original.map { $0.info.st_mode & 0o777 } ?? 0o600
			let replacement = try stage(data, beside: target, mode: mode)
			// Exchange owns the staged path once called; after a swap it may hold another writer's file.
			var transferred = false
			defer { if !transferred { unlink(replacement.path) } }
			guard url.resolvingSymlinksInPath() == target, try SettingsSnapshot.isCurrent(original, at: target) else {
				throw GuardInstallerError.settingsChanged
			}
			if let original {
				transferred = true
				try SettingsExchange.replace(original, at: target, with: replacement, data: data)
			} else if renamex_np(replacement.path, target.path, UInt32(RENAME_EXCL)) != 0 {
				if errno == EEXIST { throw GuardInstallerError.settingsChanged }
				throw posixError()
			}
		}

		/// The file is private from creation, including while its contents are being written.
		static func stage(_ data: Data, beside target: URL, mode: mode_t) throws -> URL {
			let url = target.deletingLastPathComponent().appending(path: "\(target.lastPathComponent).quadnode-recovery-\(UUID().uuidString)")
			let fd = open(url.path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, mode & 0o600)
			guard fd >= 0 else { throw posixError() }
			let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
			do {
				try handle.write(contentsOf: data)
				guard fchmod(fd, mode) == 0 else { throw posixError() }
				try handle.close()
				return url
			} catch {
				unlink(url.path)
				throw error
			}
		}

		static func posixError() -> POSIXError { POSIXError(.init(rawValue: errno) ?? .EIO) }
	}
#endif
