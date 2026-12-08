import Foundation

public extension DesktopAppLink {
	static var standardSessionsDirectory: URL {
		URL.applicationSupportDirectory.appending(path: "Claude/claude-code-sessions", directoryHint: .isDirectory)
	}

	/// Adds Keeper and running custom profiles to the standard desktop data directories.
	static func index(applicationSupport: URL, runningProfiles: [URL]) -> Index {
		let instances = applicationSupport.appending(path: "claude-keeper/instances")
		let profiles = [applicationSupport.appending(path: "Claude"), applicationSupport.appending(path: "Claude-3p")] + children(of: instances, directories: true) + runningProfiles
		var result: Index = [:]
		var seen: Set<String> = []
		// By path: one profile can arrive with and without a trailing slash, which URL equality tells apart.
		for profile in profiles.map({ $0.standardizedFileURL.resolvingSymlinksInPath() }) where seen.insert(profile.path).inserted {
			let directory = profile.appending(path: "claude-code-sessions", directoryHint: .isDirectory)
			read(directory, profile: profile, into: &result)
		}
		return result
	}

	/// Reads a single profile's `claude-code-sessions` directory.
	static func index(directory: URL = standardSessionsDirectory) -> Index {
		var result: Index = [:]
		read(directory, profile: directory.deletingLastPathComponent(), into: &result)
		return result
	}

	private static func read(_ directory: URL, profile: URL, into index: inout Index) {
		let signedIn = signedInAccount(profile: profile)
		for account in children(of: directory, directories: true) {
			let isOtherAccount = signedIn.map { $0.lowercased() != account.lastPathComponent.lowercased() } ?? false
			for org in children(of: account, directories: true) {
				for file in children(of: org, directories: false) where file.pathExtension == "json" && isLocalId(file.deletingPathExtension().lastPathComponent) {
					guard let data = try? Data(contentsOf: file), let entry = try? JSONDecoder().decode(Entry.self, from: data),
						  let cli = entry.cliSessionId, !cli.isEmpty, entry.sessionId == file.deletingPathExtension().lastPathComponent else { continue }
					index[cli, default: []].insert(Session(desktopId: entry.sessionId, isArchived: entry.isArchived ?? false, profileDirectory: profile, isOtherAccount: isOtherAccount, parentDesktopId: entry.parentDesktopId))
				}
			}
		}
	}

	private struct Entry: Decodable {
		let sessionId: String
		let cliSessionId: String?
		let isArchived: Bool?
		/// `spawnedFrom.sessionId`; nil when missing, garbled or not a local ID.
		let parentDesktopId: String?

		private enum CodingKeys: String, CodingKey { case sessionId, cliSessionId, isArchived, spawnedFrom }
		private struct SpawnedFrom: Decodable { let sessionId: String }

		init(from decoder: Decoder) throws {
			let container = try decoder.container(keyedBy: CodingKeys.self)
			sessionId = try container.decode(String.self, forKey: .sessionId)
			cliSessionId = try container.decodeIfPresent(String.self, forKey: .cliSessionId)
			isArchived = try container.decodeIfPresent(Bool.self, forKey: .isArchived)
			let parent = (try? container.decodeIfPresent(SpawnedFrom.self, forKey: .spawnedFrom))?.sessionId
			parentDesktopId = parent.flatMap { isLocalId($0) ? $0 : nil }
		}
	}

	private static func children(of directory: URL, directories: Bool) -> [URL] {
		let keys: Set<URLResourceKey> = [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey]
		let children = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles)
		return (children ?? []).filter {
			guard let values = try? $0.resourceValues(forKeys: keys), values.isSymbolicLink == false else { return false }
			return directories ? values.isDirectory == true : values.isRegularFile == true
		}
	}
}
