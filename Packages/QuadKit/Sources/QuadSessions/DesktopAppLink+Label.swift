import Foundation

extension DesktopAppLink {
	/// A short name for a desktop app profile: "Main" for the standard app, a Claude Keeper instance's name,
	/// otherwise the folder's name. Mirrors `DesktopProfileLaunch`'s paths without needing Application Support.
	public static func label(profileDirectory: URL) -> String {
		let parts = canonicalPath(profileDirectory).split(separator: "/").map(String.init)
		guard let last = parts.last else { return profileDirectory.lastPathComponent }
		if last == "Claude" { return "Main" }
		if parts.count >= 3, parts[parts.count - 3] == "claude-keeper", parts[parts.count - 2] == "instances" {
			return last.prefix(1).uppercased() + last.dropFirst()
		}
		return last
	}

	/// The sorted, distinct profile labels of a CLI session's desktop records; empty when it has none.
	public static func labels(cliSessionId: String, index: Index) -> [String] {
		let profiles = (index[cliSessionId] ?? []).compactMap(\.profileDirectory)
		return Set(profiles.map(label(profileDirectory:))).sorted()
	}

	/// How many distinct profile directories the index's records come from.
	public static func profileCount(index: Index) -> Int {
		Set(index.values.joined().compactMap { $0.profileDirectory.map(canonicalPath) }).count
	}

	private static func canonicalPath(_ url: URL) -> String {
		url.standardizedFileURL.resolvingSymlinksInPath().path
	}
}
