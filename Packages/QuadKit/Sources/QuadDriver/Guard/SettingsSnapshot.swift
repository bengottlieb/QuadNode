import Foundation

#if os(macOS)
	struct SettingsSnapshot {
		let data: Data
		let info: stat

		static func read(_ url: URL) throws -> Self? {
			let fd = open(url.path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK)
			if fd < 0, errno == ENOENT { return nil }
			guard fd >= 0 else { throw GuardSettingsFile.posixError() }
			let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
			var info = stat()
			guard fstat(fd, &info) == 0 else { throw GuardSettingsFile.posixError() }
			guard info.st_mode & S_IFMT == S_IFREG else { throw GuardInstallerError.settingsNotEditable }
			return try Self(data: handle.readToEnd() ?? Data(), info: info)
		}

		static func isCurrent(_ original: Self?, at url: URL) throws -> Bool {
			var current = stat()
			if lstat(url.path, &current) != 0 {
				if errno == ENOENT { return original == nil }
				throw GuardSettingsFile.posixError()
			}
			guard let info = original?.info else { return false }
			return current.st_dev == info.st_dev && current.st_ino == info.st_ino && current.st_size == info.st_size
				&& current.st_ctimespec.tv_sec == info.st_ctimespec.tv_sec && current.st_ctimespec.tv_nsec == info.st_ctimespec.tv_nsec
		}
	}
#endif
