#if os(macOS)
	import Foundation
	import Darwin

	/// Electron desktop instances share a bundle identifier, and Launch Services can omit a second PID.
	enum DesktopAppInstances {
		static let bundleIdentifier = "com.anthropic.claudefordesktop"

		struct Instance: Hashable, Sendable {
			var pid: Int32
			var startedAt: Date
			var profileDirectory: URL?
		}

		enum Target: Equatable {
			case running(Instance), stopped, duplicated, unknown
		}

		static func target(profile: URL, instances: [Instance]) -> Target {
			let matching = instances.filter { $0.profileDirectory?.path == profile.path }
			if matching.count == 1, let instance = matching.first { return .running(instance) }
			if matching.count > 1 { return .duplicated }
			if matching.isEmpty, instances.allSatisfy({ $0.profileDirectory != nil }) { return .stopped }
			return .unknown
		}

		@concurrent static func snapshot() async -> [Instance] { running() }

		static func runningProfileDirectories() -> [URL] {
			running().compactMap(\.profileDirectory)
		}

		static func running() -> [Instance] {
			var pids = [pid_t](repeating: 0, count: Int(max(0, proc_listallpids(nil, 0))) + 64)
			while true {
				let count = Int(proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride)))
				guard count > 0 else { return [] }
				if count < pids.count { return pids.prefix(count).compactMap(instance) }
				pids += Array(repeating: 0, count: pids.count)
			}
		}

		static func instance(_ pid: Int32) -> Instance? {
			guard let path = executablePath(pid), path.hasSuffix("/Contents/MacOS/Claude") else { return nil }
			let executable = URL(filePath: path)
			let bundleURL = executable.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
			guard let bundle = Bundle(url: bundleURL), bundle.bundleIdentifier == bundleIdentifier,
				  bundle.executableURL?.standardizedFileURL.path == executable.standardizedFileURL.path,
				  let startedAt = ProcessInspector.sample(pid)?.startedAt else { return nil }
			return Instance(pid: pid, startedAt: startedAt, profileDirectory: profileDirectory(pid))
		}

		static func executablePath(_ pid: Int32) -> String? {
			var buffer = [UInt8](repeating: 0, count: Int(MAXPATHLEN) * 4)
			let count = Int(proc_pidpath(pid, &buffer, UInt32(buffer.count)))
			guard count > 0 else { return nil }
			return String(bytes: buffer.prefix(count).prefix { $0 != 0 }, encoding: .utf8)
		}

		/// Chromium holds this lock in its active profile, including when the app overrides its command-line
		/// profile at startup. Only the kernel's file-descriptor paths are inspected.
		private static func profileDirectory(_ pid: Int32) -> URL? {
			let bytes = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, nil, 0)
			guard bytes > 0 else { return nil }
			let stride = MemoryLayout<proc_fdinfo>.stride
			var descriptors = [proc_fdinfo](repeating: proc_fdinfo(), count: Int(bytes) / stride + 32)
			let read = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, &descriptors, Int32(descriptors.count * stride))
			guard read > 0, Int(read) < descriptors.count * stride else { return nil }
			let paths = descriptors.prefix(Int(read) / stride).compactMap { descriptor -> String? in
				guard descriptor.proc_fdtype == PROX_FDTYPE_VNODE else { return nil }
				var info = vnode_fdinfowithpath()
				let size = Int32(MemoryLayout.size(ofValue: info))
				guard proc_pidfdinfo(pid, descriptor.proc_fd, PROC_PIDFDVNODEPATHINFO, &info, size) == size else { return nil }
				return withUnsafeBytes(of: &info.pvip.vip_path) { bytes in
					let path = bytes.prefix { $0 != 0 }
					guard path.suffix(lockSuffix.utf8.count).elementsEqual(lockSuffix.utf8) else { return nil }
					return String(bytes: path, encoding: .utf8)
				}
			}
			return profileDirectory(lockedPaths: paths)
		}

		private static let lockSuffix = "/Local Storage/leveldb/LOCK"

		static func profileDirectory(lockedPaths: [String]) -> URL? {
			let roots = Set(lockedPaths.filter { $0.hasSuffix(lockSuffix) }.map { String($0.dropLast(lockSuffix.count)) })
			// Embedded browser partitions have their own lock under <profile>/Partitions/<partition>/.
			let profiles = roots.filter { path in
				URL(filePath: path).deletingLastPathComponent().lastPathComponent != "Partitions"
			}
			guard profiles.count == 1, let path = profiles.first else { return nil }
			return URL(filePath: path, directoryHint: .isDirectory).standardizedFileURL.resolvingSymlinksInPath()
		}
	}
#endif
