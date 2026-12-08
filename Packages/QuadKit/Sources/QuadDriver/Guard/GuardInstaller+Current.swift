import CryptoKit
import Foundation

#if os(macOS)
	extension GuardInstaller {
		/// Whether the installed helper is the app's own: its SHA-256 equals the bundled helper's. False when either is
		/// missing or unreadable. A helper is only replaced when the guard is reinstalled, so an older one may lack checks
		/// a newer app relies on (a moved session's mark).
		public func isHelperCurrent(bundled: URL = GuardInstaller.bundledHelperURL) -> Bool {
			guard let installed = Self.sha256(of: helperURL), let bundled = Self.sha256(of: bundled) else { return false }
			return installed == bundled
		}

		/// At launch: while the guard is installed, replaces an installed helper that isn't the bundled one (left by an
		/// older app) with the bundled one. Only the helper is copied; the settings file is only read. Returns whether
		/// it copied.
		@discardableResult public func refreshHelperIfOutdated(helperSource: URL = GuardInstaller.bundledHelperURL) throws -> Bool {
			guard FileManager.default.isExecutableFile(atPath: helperSource.path(percentEncoded: false)), isInstalled, !isHelperCurrent(bundled: helperSource) else { return false }
			try copyHelper(from: helperSource)
			return true
		}

		private static func sha256(of url: URL) -> SHA256.Digest? {
			guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
			return SHA256.hash(data: data)
		}
	}
#endif
