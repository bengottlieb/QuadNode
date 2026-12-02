import Foundation

public extension DesktopAppLink {
	/// A profile whose saved records for the session are all filed under an account it is no longer signed in to.
	static func otherAccountProfile(cliSessionId: String, index: Index) -> URL? {
		let records = index[cliSessionId] ?? []
		guard !records.isEmpty, records.allSatisfy(\.isOtherAccount) else { return nil }
		return records.compactMap(\.profileDirectory).min { $0.path < $1.path }
	}

	struct OtherAccountError: LocalizedError {
		public let profile: URL

		public init(profile: URL) { self.profile = profile }

		public var errorDescription: String? {
			"This session belongs to a different account than the one the desktop app (\(profile.lastPathComponent)) is signed in to. Sign in to that account in the desktop app to open it."
		}
	}

	/// The account a profile is signed in to. `config.json` also caches OAuth tokens, so only this key is decoded.
	internal static func signedInAccount(profile: URL) -> String? {
		guard let data = try? Data(contentsOf: profile.appending(path: "config.json")) else { return nil }
		return (try? JSONDecoder().decode(ProfileConfig.self, from: data))?.lastKnownAccountUuid
	}

	private struct ProfileConfig: Decodable {
		let lastKnownAccountUuid: String?
	}
}
